# payload/scripts/lib/gate.sh — one gate: every heavy command asks it, and it admits on the machine's
# present reading, in a held order, a request's number and turn outliving the call that asked.
#
# The store, `${BIONIC_GATE_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate}`, one per machine:
#   requests/<id>  one file a request, <id> the highest present plus one. Lines: key= kind=<landing|work|follow|whole>
#     who=<session id>:<agent> tree= asked= holder=<pid>:<start>; a landing's run: landing= within= record=; handed
#     back: holder=- left=; class=; admitted: admitted= promise=<mem>:<cores>:<seconds> load= cpu0=; ended: ended=
#     rc=<n|gone>, and by= why= from stop-run; looked=<now> looks=<n> while waiting; passed=<id> each passed over;
#     run=<epoch>:<run> by each asking run (BIONIC_GATE_RUN). An unknown line is ignored.
#   cost/<project>%<key>  three runs a blob, <seconds>:<epoch>:<load>:<cores>:<blob>:<record>:<its epoch>, newest last
#     (`/` in the key written `%`); the record, a day's fastest pass, is on each since only three stay.
#   cost/landed    `gate_landed`'s lines, newest last: <cores> <seconds> <epoch> <agent> <plan>
#   leases/<landing>.lease, leases/seq   THE LEASE
#   idle, lock/    the memory reading and the load when nothing was admitted; the lock every decision is under
#   head           the id the last decision found next, then how many were admitted
#   reach          THE REACH
#   ratios, factor  of `_gate_ratio`, `_gate_factor_put`
#   line           THE LINE
#   marks/<nonce>  THE MARK: agent= sid= at=, written by the suite wall alone (`gate_mark_put`)
#
#   gate_ask <kind> <key> [--within <s>] [--class <heavy class>]   rc 0, the id on stdout: admitted.
#       rc 75: an admission it carries unconfirmed (one line on stderr, nothing filed), or not admitted
#       in time (its turn kept for the same who's next ask). rc 143: TERM while waiting. rc 2: usage or store.
#   gate_end <id> <rc> [--by <sid> [--why <reason>]]   ends the run, recording its seconds and cores; rc 2
#       if never admitted. --by: stop-run's end, admitted or not, no seconds.
#   gate_run_times <run>   asked=<first> [admitted=<last, all let in>] of its requests; rc 1 none
#   gate_state   share= reserve= used= admitted= waiting= landing-waiting= load=<1m>/<5m> promised=
#   gate_room [--plan <plan>] [--owed <n>]...   THE WRITER'S PROMISE
#   gate_idle    rc 0: what runs fits the cores the share leaves other programs, never under one, as no reading fits
#       none; rc 1: not, or unread, GATE_BUSY saying what runs. Asked with no agent open: the queue's own work counts.
#       Given <cores> <programs> it judges those
#   gate_share   the machine's share, 1 to 100 (else 92)
# Verbs that take the lock run the scan, which reaps and prunes. Knobs: BIONIC_GATE_POLL (2 s),
# BIONIC_GATE_KEEP (seconds a closed request is kept, 86400), BIONIC_GATE_LOCK_TRIES (500 × 0.02 s).
#
# Admission takes the head of the order (whole, then landing, then work and follow by asked, then id) while gate_usage
# fits the share and the busy cores, faded promises and its own fit `_gate_line`; one untaken is passed over
# (THE TURN). A whole request, the whole suite's run, is admitted alone: while it waits nothing else is, so what is
# admitted ends. Follow is how release 2.13.0 asks for one file of that run. Unknown memory admits only into an idle
# gate. Bash 3.2.
#
# [WALL: tests/gate.test.sh]

# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

bionic_need resources.sh _res_used_pct
bionic_need alive.sh alive_run
bionic_need time.sh _time_epoch

_GATE_KEEP_DEFAULT=86400
_GD=""        # the store, set by each verb
_GATE_ME=""   # the pid of the shell taking the lock (a `$( )` subshell is not `$$`)

gate_dir() {
  printf '%s\n' "${BIONIC_GATE_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate}"
}

gate_share() {
  local v=''
  { read -r v < "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/share"; } 2>/dev/null
  v="${v%%[[:space:]]*}"
  case "$v" in ''|*[!0-9]*|????*) v=92 ;; esac
  v=$((10#$v))
  { [ "$v" -ge 1 ] && [ "$v" -le 100 ]; } || v=92
  printf '%s\n' "$v"
}

# _gate_cores — the cores `_res_cores` reads, at least 1.
_gate_cores() {
  local c
  c="$(_res_cores)"
  _res_is_uint "$c" && [ "$c" -ge 1 ] || c=1
  printf '%s\n' "$c"
}

# gate_reserve_ok <value> — rc 0 for a decimal of at most nine characters, at most the cores.
gate_reserve_ok() {
  local c
  case "${1:-}" in ''|.*|*.|*[!0-9.]*|*.*.*|??????????*) return 1 ;; esac
  c="$(_gate_cores)"
  awk -v v="$1" -v c="$c" 'BEGIN { exit !(v + 0 <= c + 0) }'
}

# gate_reserve — bionic/reserve's first word as gate_reserve_ok admits it, else 1.
gate_reserve() {
  local v=''
  { read -r v < "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/reserve"; } 2>/dev/null
  v="${v%%[[:space:]]*}"
  gate_reserve_ok "$v" || v=1
  awk -v v="$v" 'BEGIN { printf "%.10g\n", v + 0 }'
}

# _gate_share_cores [<more>] — share × cores ÷ 100 less the reserve, at least 1, plus <more>: the one site of that product.
_gate_share_cores() {
  local c
  c="$(_gate_cores)"
  awk -v s="$(gate_share)" -v c="$c" -v r="$(gate_reserve)" -v m="${1:-}" \
    'BEGIN { x = s * c / 100 - r; if (x < 1) x = 1; if (m ~ /^[0-9]+(\.[0-9]+)?$/) x += m; printf "%.10g", x }'
}

# THE LINE: the share's cores and what finished files showed fits above them, by
# docs/adrs/adr-148-the-machine-is-filled-by-what-is-measured.md. `line`: `<cores above> <since> <work>`, then
# `<time over record> <running>` a pass.
_gate_line() {
  local m=''
  { read -r m _ < "$_GD/line"; } 2>/dev/null
  _gate_share_cores "$m"
}
# _gate_line_put <admitted> <record> <seconds> — judges the last passes, as many as run at once and at least three. One
# more file adds one part in <running> of the work, so a smaller loss is no slowing.
_gate_line_put() {
  local b step=''
  { read -r _ step _ < "$_GD/factor"; } 2>/dev/null
  b="$(_res_load_cores 2>/dev/null)"
  awk -v L="$_GD/line" -v a="$1" -v rec="$2" -v s="$3" -v now="$(_res_now)" -v n="$((_G_UNF + 1))" -v wait="$_G_WAIT" \
    -v room="$(_gate_line)" -v b="$b" -v f="$(_gate_faded "$(_res_now)" "$b")" -v step="$step" "$_GATE_PICK_AWK"'
    BEGIN {
      getline l < L; split(l, h, " "); up = h[1] + 0; since = h[2] + 0; work = h[3] + 0
      if (a + 0 < since) exit 1
      while ((getline l < L) > 0) { split(l, h, " "); t[++m] = h[1]; r[m] = h[2] }
      t[++m] = s / rec; r[m] = n
      need = n > 3 ? n : 3; first = 1
      if (m >= need) {
        first = m - need + 1
        for (i = first; i <= m; i++) { v[i - first + 1] = t[i] + 0; at += r[i] / need }
        sortv(v, need); slow = median(v, need); done = at / slow; was = up
        if (slow <= 1 + 1 / (at > 3 ? at : 3)) { work = done; if (wait > 0 && b + f + step > room + 0) up += step }
        else if (done < work) up = up < 0.02 ? 0 : up / 2
        if (up != was) { since = now; first = m + 1 }
      }
      printf "%.2f %d %.3f\n", up, since, work
      for (i = first; i <= m; i++) printf "%.3f %d\n", t[i], r[i]
    }' < /dev/null > "$_GD/line.new" && mv "$_GD/line.new" "$_GD/line"
}

# gate_width — `_gate_share_cores` floored, at least 1.
gate_width() {
  awk -v l="$(_gate_share_cores)" 'BEGIN { w = int(l); if (w < 1) w = 1; print w }'
}

_gate_lock() {  # rc 0 holding $_GD/lock; rc 1 past its bound
  local lk="$_GD/lock" n="${BIONIC_GATE_LOCK_TRIES:-500}" i=0 was=- at=''
  case "$n" in ''|0|*[!0-9]*) n=500 ;; esac
  _GATE_ME=""; ! bionic_need root.sh bionic_id || ! bionic_id || _GATE_ME="${BIONIC_ID%%.*}"
  while ! _slots_claim "$lk" "$_GATE_ME"; do
    i=$((i + 1)); [ "$i" -lt "$n" ] || return 1
    _slots_pid_read "$lk"
    if [ "$_SLOTS_PID" != "$was" ] || [ "$SECONDS" != "$at" ]; then
      was="$_SLOTS_PID" at="$SECONDS"
      if _gate_stale "$lk" && _gate_steal "$lk"; then continue; fi
    fi
    sleep 0.02
  done
}

_gate_stale() {
  case "$(_slots_state "$1")" in
    dead|orphan) return 0 ;;
    live) _slots_old "$1" ;;
    *) return 1 ;;
  esac
}

# _gate_steal <lock> — drop a stale lock, one stealer at a time, by a token beside it.
_gate_steal() {
  local p tok="$1.steal"
  p="$(_slots_pid_of "$1")"
  if ! mkdir "$tok" 2>/dev/null; then
    _slots_old "$tok" && rmdir "$tok" 2>/dev/null
    return 1
  fi
  if [ "$(_slots_pid_of "$1")" = "$p" ] && _gate_stale "$1"; then
    _slots_drop "${1%/*}" "$1"; rmdir "$tok" 2>/dev/null; return 0
  fi
  rmdir "$tok" 2>/dev/null
  return 1
}

_gate_held() { _gate_lock && return 0; echo "gate: the lock could not be had" >&2; return 1; }

# _gate_scanned -> _G_READING; rc 2 the store, rc 1 the lock
_gate_scanned() {
  _gate_store || return 2
  _gate_held || return 1
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  _gate_unlock
  _G_READING="$reading"
}

_gate_unlock() {
  [ "$(_slots_pid_of "$_GD/lock")" = "$_GATE_ME" ] && rm -rf "$_GD/lock"
}

# _gate_ancestor <pid>... — rc 0 when a <pid> is the lock taker or an ancestor (_G_ANC); else _G_WALK.
_gate_ancestor() {
  local p="$_GATE_ME" i=0 q
  _G_ANC='' _G_WALK=''
  while [ -n "$p" ] && [ "$p" -gt 1 ] && [ "$i" -lt 64 ]; do
    for q in "$@"; do
      [ "$p" = "$q" ] && { _G_ANC="$p"; return 0; }
    done
    p="$(ps -o ppid= -p "$p" 2>/dev/null)"; p="${p//[!0-9]/}"
    i=$((i + 1))
  done
  _G_WALK="$i:$p"
  return 1
}

_gate_read() {  # <file> — sets _R_<field> from its lines (a later line wins); rc 1 unreadable
  local l
  _gate_take '' || :
  [ -r "$1" ] || return 1
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in
      key=*) _R_key="${l#key=}" ;;
      kind=*) _R_kind="${l#kind=}" ;;
      who=*) _R_who="${l#who=}" ;;
      tree=*) _R_tree="${l#tree=}" ;;
      asked=*) _R_asked="${l#asked=}" ;;
      holder=*) _R_holder="${l#holder=}" ;;
      admitted=*) _R_admitted="${l#admitted=}" ;;
      promise=*) _R_promise="${l#promise=}" ;;
      ended=*) _R_ended="${l#ended=}" ;;
      rc=*) _R_rc="${l#rc=}" ;;
      landing=*) _R_landing="${l#landing=}" ;;
      within=*) _R_within="${l#within=}" ;;
      record=*) _R_record="${l#record=}" ;;
      left=*) _R_left="${l#left=}" ;;
      load=*) _R_load="${l#load=}" ;;
      class=*) _R_class="${l#class=}" ;;
      cpu0=*) _R_cpu0="${l#cpu0=}" ;;
    esac
  done < "$1"
}

# _gate_pass: every request read in one awk, paths on stdin, one row each joined by \037.
_gate_pass() {  # <path>... -> _G_ROWS
  _G_ROWS=''
  [ -e "${1:-}" ] || return 0
  _G_ROWS="$(printf '%s\n' "$@" | awk -v F='key kind who tree asked holder admitted promise ended rc landing within record left load class cpu0' '
    BEGIN { n = split(F, k, " "); for (i = 1; i <= n; i++) at[k[i]] = i }
    { f = $0; split("", v); r = (getline l < f); if (r < 0) { print f; next }
      while (r > 0) { j = index(l, "="); if (j > 1 && (substr(l, 1, j - 1) in at)) v[at[substr(l, 1, j - 1)]] = substr(l, j + 1); r = (getline l < f) }
      close(f); o = f; for (i = 1; i <= n; i++) o = o "\037" v[i]; print o }' 2>/dev/null)"
}
_gate_take() {  # <row> -> rc 0, _G_FILE and the _R_ fields set; rc 1 for no fields
  IFS=$'\037' read -r _G_FILE _R_key _R_kind _R_who _R_tree _R_asked _R_holder _R_admitted _R_promise _R_ended _R_rc \
    _R_landing _R_within _R_record _R_left _R_load _R_class _R_cpu0 <<< "$1"
  case "$1" in *$'\037'*) ;; *) return 1 ;; esac
}

_gate_alive() {  # the request last read has a live holder (holder=- is nobody)
  case "$_R_holder" in ''|-) return 1 ;; esac
  if [ -n "${_G_SEEN:-}" ]; then alive_seen "${_R_holder%%:*}" "${_R_holder#*:}"
  else alive_run "${_R_holder%%:*}" "${_R_holder#*:}"; fi
}
_gate_seen() {
  local f k y w t a h m p e r
  while IFS=$'\037' read -r f k y w t a h m p e r; do
    [ -n "$e" ] || set -- "$@" "${h%%:*}"
  done <<< "$_G_ROWS"
  alive_read "$@"; _G_SEEN=1
}

# _gate_num <string> — rc 0, _G_NUM its decimal value (never octal), for 1 to 15 digits.
_gate_num() {
  _G_NUM=''
  case "${1:-}" in ''|*[!0-9]*|????????????????*) return 1 ;; esac
  _G_NUM=$((10#$1))
}

# _gate_open — after _gate_read: rc 0 when open. Sets _R_state: waiting, admitted, ended, killed
# (rc over 128), dying (admitted, holder dead, unreaped) or gone (never admitted, nobody's).
_gate_open() {
  if [ -n "$_R_ended" ]; then
    _R_state=ended
    if _gate_num "$_R_rc" && [ "$_G_NUM" -gt 128 ]; then _R_state=killed; fi
  elif _gate_alive; then
    if [ -n "$_R_admitted" ]; then _R_state=admitted; else _R_state=waiting; fi
  elif [ -n "$_R_admitted" ]; then _R_state=dying
  else _R_state=gone
  fi
  case "$_R_state" in waiting|admitted) return 0 ;; esac
  return 1
}

# _gate_reap <file> — under the lock: a dead admitted request is written ended=<now> rc=137.
_gate_reap() {
  _R_ended="$(_res_now)" _R_rc=137
  printf 'ended=%s\nrc=137\n' "$_R_ended" >> "$1"
  _gate_reap_fact "${1##*/}"
}
# The killed run's `ev=run` rc=137 line goes to the run log its record= names. Soft.
_gate_reap_fact() {  # <id> -> the reaped request's run line in its run's log
  case "$_R_record" in /*/*) ;; *) return 0 ;; esac
  bionic_need line.sh landing_key && bionic_need line.sh line_value || return 0
  line_run_event "$_R_record" rc=137 "key=$_R_key" "kind=$_R_kind" "tree=$_R_tree" \
    "landing=$_R_landing" "request=$1" >/dev/null 2>&1 || :
}

# _gate_holder <id> <holder> — under the lock: the holder rewritten; `-` adds left=<now>.
_gate_holder() { _gate_fold "$1" '' "$2"; }
# _gate_fold <id> [<looked>] [<holder>] [<named>] — under the lock: one looked= line; looks= counts each <looked>,
# named= the head it found
_gate_fold() {
  local f="$_GD/requests/$1" t=''
  [ "${3:-}" != - ] || t="$(_res_now)"
  awk -v n="${2:-}" -v h="${3:-}" -v t="$t" -v m="${4:-}" 'h != "" && /^(holder|left)=/ { next } /^looked=/ { l = $0; next }
    n != "" && /^named=/ { next }
    /^looks=/ { c = substr($0, 7) + 0; next } { print }
    END { if (n != "") { l = "looked=" n; c++ } if (l != "") print l; if (c) print "looks=" c; if (n != "" && m != "") print "named=" m
      if (h != "") print "holder=" h; if (t != "") print "left=" t }' \
    "$f" > "$_GD/requests/.$1.tmp" && mv "$_GD/requests/.$1.tmp" "$f"
}

# _gate_common_dir <dir> — the repository's common git directory; rc 1 outside one.
_gate_common_dir() {
  [ -d "${1:-}" ] || return 1
  bionic_need root.sh git_common_dir || return 1
  git_common_dir "$1"
}

# _gate_project [<dir>] — eight hex digits, the cksum of the repository's common git directory.
_gate_project() {
  local d="${1:-}" c crc
  [ -n "$d" ] || d="$(pwd -P)"
  c="$(_gate_common_dir "$d")" || c=''
  [ -n "$c" ] || c="$(cd "$d" 2>/dev/null && pwd -P)" || c=''
  [ -n "$c" ] || c="$d"
  crc="$(printf '%s' "$c" | cksum)"; crc="${crc%%[!0-9]*}"
  printf '%08x\n' "${crc:-0}"
}

_gate_cost_file() {  # <key> <project> -> its cost file, cost/<project>%<key>
  printf '%s/cost/%s%%%s\n' "$_GD" "$2" "${1//\//%}"
}

# _gate_cost_home <key> <project> -> whose record answers: its own, else the last to run it.
_gate_cost_home() {
  local f n=''
  if [ ! -s "$(_gate_cost_file "$1" "$2")" ]; then
    for f in "$_GD"/cost/????????%"${1//\//%}"; do [ ! -s "$f" ] || { [ -n "$n" ] && [ ! "$f" -nt "$n" ]; } || n="$f"; done
  fi
  n="${n##*/}"; n="${n:0:8}"; printf '%s\n' "${n:-$2}"
}

# _gate_class_heavy <class> — rc 0 for a heavy class of lib/cmd-class.sh.
_gate_class_heavy() {
  [ -n "${1:-}" ] || return 1
  bionic_need cmd-class.sh cmd_class_heavy || return 1
  cmd_class_heavy "$1"
}

# _gate_cores_for <kind> [<class>] [<key> <project>] [<busy> <faded>] — the promise: the key's kept cores (no key,
# their middle; none, the suite cost) × k; whole, or an unmeasured class that fills it, the room.
_gate_cores_for() {
  local c='' b f k=1 m='' s=''
  { read -r k m s < "$_GD/factor"; } 2>/dev/null
  if [ "${1:-work}" != whole ]; then
    if [ -n "${3:-}" ]; then c="$(_gate_cost_cores "$3" "$4" "$k")"; m="$s"; fi
    if [ -n "$c" ] || ! _gate_class_heavy "${2:-}" || ! cmd_class_fills "$2"; then
      printf '%s\n' "${c:-${m:-$(_res_suite_cores)}}"
      return
    fi
  fi
  if [ "$#" -ge 6 ]; then b="$5" f="$6"; else b="$(_res_load_cores 2>/dev/null)"; f="$(_gate_faded "$(_res_now)" "$b")"; fi
  awk -v l="$(_gate_line)" -v b="$b" -v f="$f" 'BEGIN { x = int(l - b - f); print (x < 1 ? 1 : x) }'
}

# _gate_ratio <promise:admitted> — at a run's end: keeps (load - idle load) × k ÷ cores.
_gate_ratio() {
  local i='' k=1 r
  [ "$_G_WHOLE" = 0 ] || return 0
  { { read -r r; read -r i; } < "$_GD/idle"; read -r k r < "$_GD/factor"; } 2>/dev/null
  r="$(printf '%s%s\n' "$_G_PROM" "$1" | awk -F: -v now="$(_res_now)" -v b="$(_res_load_cores 2>/dev/null)" -v i="$i" \
      -v k="$k" 'NF >= 3 { w = (now - $NF) / 60; if (w > 1) w = 1; if (w > 0) c += $2 * w }
    END { if (c > 0 && (b "," i) ~ /^[0-9]+(\.[0-9]+)?,[0-9]+(\.[0-9]+)?$/) printf "%.3g\n", (b - i) * k / c }')"
  [ -n "$r" ] || return 0
  { tail -n 59 "$_GD/ratios" 2>/dev/null; printf '%s\n' "$r"; } > "$_GD/ratios.new" && mv "$_GD/ratios.new" "$_GD/ratios"
}

# The robust pick: of three or more, the largest at or under twice their median; else the largest.
_GATE_PICK_AWK='
function sortv(a, n,   i, j, x) { for (i = 2; i <= n; i++) { x = a[i]; for (j = i - 1; j >= 1 && a[j] > x; j--) a[j + 1] = a[j]; a[j + 1] = x } }
function median(a, n) { return (n % 2 ? a[(n + 1) / 2] : (a[n / 2] + a[n / 2 + 1]) / 2) }
function pick(a, n,   k, m) { if (n < 1) return 0; sortv(a, n); k = n; if (n >= 3) { m = median(a, n); while (k > 1 && a[k] > 2 * m) k-- }; return a[k] }
'

_gate_cost_runs() {
  awk -F: -v b="${2:-}" 'b == "" { l[++n] = $0; next } NF >= 5 && $5 == b { l[++n] = $0 }
    END { for (i = (b == "" && n > 3 ? n - 2 : 1); i <= n; i++) print l[i] }' "$1" 2>/dev/null
}

# _gate_cost_cores <key> <project> [<k>] -> the kept cores' robust pick × k
_gate_cost_cores() {
  _gate_cost_runs "$(_gate_cost_file "$1" "$2")" | awk -F: -v k="${3:-}" "$_GATE_PICK_AWK"'
    NF >= 4 && $4 ~ /^[0-9]+(\.[0-9]+)?$/ { n++; v[n] = $4 + 0; t[n] = $4 }
    END { if (n == 0) exit; p = pick(v, n); for (i = 1; i <= n; i++) if (t[i] + 0 == p) { print (k == "" || k == 1 ? t[i] : int(p * k * 100 + 0.5) / 100); exit } }'
}

# _gate_factor_put — at a run's end: k, the ratios' median, 1 to 3; the keys' middle, else the suite cost; that cost; each × k.
_gate_factor_put() {
  set -- "$_GD"/cost/*%*; [ -e "$1" ] || set --
  awk -F: -v R="$_GD/ratios" -v s="$(_res_suite_cores)" "$_GATE_PICK_AWK"'
    function kept(  i, m) { if (!n) return; for (i = (n > 3 ? n - 2 : 1); i <= n; i++) w[++m] = v[i]; c[++nc] = pick(w, m); n = 0 }
    function x(a) { return int(a * k * 100 + 0.5) / 100 }
    FNR == 1 { kept() }
    NF >= 4 && $4 ~ /^[0-9]+(\.[0-9]+)?$/ { v[++n] = $4 + 0 }
    END { kept(); while ((getline l < R) > 0) if (l ~ /^-?[0-9]+(\.[0-9]+)?$/) r[++nr] = l + 0
      k = 1; if (nr) { sortv(r, nr); k = median(r, nr) }; if (k < 1) k = 1; if (k > 3) k = 3
      if (nc) sortv(c, nc); print k, x(nc ? median(c, nc) : s), x(s) }' "$@" < /dev/null > "$_GD/factor.new" && mv "$_GD/factor.new" "$_GD/factor"
}

# _gate_seconds <key> <project> [<load now>] [<blob>] -> the promised whole seconds: the kept durations' robust
# pick, 0 with none; three or more all loaded, the median scaled by load now over each run's (0.5..4), at most the
# largest, rounded up.
_gate_seconds() {
  local f keyed=1 now
  f="$(_gate_cost_file "$1" "$2")"
  [ -s "$f" ] || { f="$_GD/cost/${1//\//%}"; keyed=0; }
  [ -s "$f" ] && { [ "$keyed" = 1 ] || [ -z "${4:-}" ]; } || { echo 0; return 0; }
  if [ "$#" -ge 3 ]; then now="$3"; else now="$(_res_load_cores 2>/dev/null)"; fi
  _gate_cost_runs "$f" "${4:-}" | awk -F: -v keyed="$keyed" -v now="$now" "$_GATE_PICK_AWK"'
    function num(s) { return s ~ /^[0-9]+(\.[0-9]+)?$/ }
    { n++
      if (keyed) { v[n] = $1 + 0; if (NF >= 3 && num($3)) { ld[n] = $3 + 0; nl++ } }
      else v[n] = (NF >= 3 ? $3 : $1) + 0 }
    END {
      if (n >= 3 && nl == n && num(now)) {
        nw = (now + 0 < 1 ? 1 : now + 0); mx = 0
        for (i = 1; i <= n; i++) {
          th = (ld[i] < 1 ? 1 : ld[i])
          f = nw / th
          if (f < 0.5) f = 0.5; if (f > 4) f = 4
          s[i] = v[i] * f; if (v[i] > mx) mx = v[i]
        }
        sortv(s, n); m = median(s, n); if (m > mx) m = mx
        c = int(m); if (c < m) c++
        printf "%d\n", c; exit
      }
      printf "%d\n", pick(v, n)
    }'
}

# _gate_promise <key> [<tree>] [<kind>] [<class>] [<busy> <faded>] -> 0:<cores>:<seconds>.
_gate_promise() {
  local pk
  pk="$(_gate_project "${2:-}")"
  [ -n "${4:-}" ] || pk="$(_gate_cost_home "$1" "$pk")"
  if [ "$#" -ge 6 ]; then
    printf '0:%s:%s\n' "$(_gate_cores_for "${3:-work}" "$4" "$1" "$pk" "$5" "$6")" "$(_gate_seconds "$1" "$pk" "$5")"
  else
    printf '0:%s:%s\n' "$(_gate_cores_for "${3:-work}" "${4:-}" "$1" "$pk")" "$(_gate_seconds "$1" "$pk")"
  fi
}

# _gate_scan — under the lock: tallies open requests and held leases. Sets
#   _G_UNF   admitted and unfinished         _G_WHOLE  one of them is whole
#   _G_PROM  their "<mem>:<cores>:<seconds>:<admitted>" lines
#   _G_WAIT  waiting, _G_WAITED s; _G_RAN s run      _G_LWAIT  of them, landings      _G_QUEUE "<kind> <asked> <id> <key>" lines
#   _G_LAND  open landing requests, "L <landing> <asked> <id> <1 if admitted>"
#   _G_EBB   "E:<promise>:<admitted>:<ended>" lines, ended this minute, whole aside   _G_LASTIN newest admitted=
# It removes spent leases, reaps, ends finished landing requests, prunes closed ones past the keep.
_gate_scan() {
  local f id row keep="${BIONIC_GATE_KEEP:-$_GATE_KEEP_DEFAULT}" now='' born old=() ids=''
  if _gate_num "$keep"; then
    keep="$_G_NUM"
  else
    if [ -z "${_GATE_KEEP_SAID:-}" ]; then
      _GATE_KEEP_SAID=1
      echo "gate: BIONIC_GATE_KEEP='${keep:0:20}' is not a whole number of seconds; $_GATE_KEEP_DEFAULT is used" >&2
    fi
    keep="$_GATE_KEEP_DEFAULT"
  fi
  _G_UNF=0 _G_WHOLE=0 _G_PROM='' _G_WAIT=0 _G_WAITED=0 _G_RAN=0 _G_LWAIT=0 _G_QUEUE='' _G_LAND='' _G_DONE_FOR='' _G_DONE='' _G_EBB=''
  ! _gate_num "$(_res_now)" || now="$_G_NUM"
  _gate_reach "${now:--}" "$keep"
  if [ -d "$_GD/leases" ]; then
    for f in "$_GD"/leases/*.lease; do
      _gate_lease_read "$f" || continue
      _gate_lease_state
      [ "$_L_state" = held ] || rm -f "$f"
    done
  fi
  _gate_pass ${_G_PATHS[@]+"${_G_PATHS[@]}"}
  _gate_seen
  while IFS= read -r row <&3; do
    _gate_take "$row" || continue
    f="$_G_FILE"; id="${f##*/}"
    case "$id" in *[!0-9]*) continue ;; esac
    ! _gate_num "$_R_admitted" || [ "$_G_NUM" -le "$_G_LASTIN" ] || _G_LASTIN="$_G_NUM"
    if ! _gate_open; then
      case "$_R_state" in
        dying) _gate_reap "$f"; ids="$ids $id"; continue ;;
        gone) if [ "$_R_kind" = landing ] && _gate_landing_end "$f"; then :
              elif [ "${_R_holder:--}" != - ] && [ -n "$now" ]; then   # its child has a minute to hand it back
                if ! _gate_num "$_R_left"; then printf 'left=%s\n' "$now" >> "$f"
                elif [ "$((now - _G_NUM))" -ge 60 ]; then _gate_gone "$f" "$now" holder-gone
                fi
              fi
              born="${_R_ended:-$_R_asked}" ;;
        *) born="$_R_ended" ;;
      esac
      if ! _gate_num "$born" || [ -z "$now" ]; then [ -n "$_R_ended" ] || ids="$ids $id"; continue; fi
      born="$_G_NUM"
      if [ "$((now - born))" -gt "$keep" ]; then old[${#old[@]}]="$f"
      elif [ -z "$_R_ended" ] || [ "$((now - born))" -lt 60 ]; then ids="$ids $id"
      fi
      [ "$((now - born))" -ge 60 ] || [ -z "$_R_admitted" ] || [ -z "$_R_ended" ] || [ "$_R_kind" = whole ] \
        || _G_EBB="${_G_EBB}E:${_R_promise}:${_R_admitted}:${_R_ended}
"
      continue
    fi
    ids="$ids $id"
    [ -z "$_R_landing" ] || _G_LAND="${_G_LAND}L ${_R_landing} ${_R_asked} ${id} ${_R_admitted:+1}
"
    if [ -n "$_R_admitted" ]; then
      _G_UNF=$((_G_UNF + 1)); [ -z "$now" ] || ! _gate_num "$_R_admitted" || _G_RAN=$((_G_RAN + now - _G_NUM))
      [ "$_R_kind" != whole ] || _G_WHOLE=1
      _G_PROM="${_G_PROM}${_R_promise}:${_R_admitted}
"
    else
      _G_WAIT=$((_G_WAIT + 1)); [ -z "$now" ] || ! _gate_num "$_R_asked" || _G_WAITED=$((_G_WAITED + now - _G_NUM))
      [ "$_R_kind" != landing ] || _G_LWAIT=$((_G_LWAIT + 1))
      _G_QUEUE="${_G_QUEUE}${_R_kind} ${_R_asked} ${id} ${_R_key}
"
    fi
  done 3<<< "$_G_ROWS"
  _G_SEEN=''
  [ "${#old[@]}" -eq 0 ] || printf '%s\0' "${old[@]}" | xargs -0 rm -f
  [ -z "$now" ] || printf '%s\n%s\n%s\n%s\n' "$_G_LASTIN" "${_G_FULL:-$now}" "$_G_T0" "${ids# }" > "$_GD/.reach.new" \
    && mv "$_GD/.reach.new" "$_GD/reach"
}

# THE REACH: what the last scan left open or ended this minute, and each request written since two seconds before it began.
_gate_reach() {  # [<now> <keep>] -> _G_PATHS _G_LASTIN _G_FULL _G_T0; whole when reach is unsound or a keep old
  local l='' w='' t='' ids='' i new
  _G_PATHS=() _G_LASTIN=0 _G_FULL='' _G_T0="$(clock_epoch)"
  { { read -r l; read -r w; read -r t; read -r ids; } < "$_GD/reach"; } 2>/dev/null
  case "$l:$w:$t:$_G_T0:${1-0}:$ids" in *[!0-9:\ ]*|*::*|:*) ids=-; t=0 ;; esac
  for i in $ids; do [ -f "$_GD/requests/$i" ] || ids=-; done
  if [ "$ids" != - ] && [ "$t" -le "$_G_T0" ] && { [ "$#" -eq 0 ] || { [ "$1" -ge "$w" ] && [ $(($1 - w)) -lt "$2" ]; }; } \
      && TZ=UTC0 touch -t "$(TZ=UTC0 time_local $((t - 2)) %Y%m%d%H%M.%S)" "$_GD/.reach.ref" 2>/dev/null \
      && new="$(find "$_GD/requests" -newer "$_GD/.reach.ref" -name '[0-9]*')"; then
    _G_LASTIN="$l" _G_FULL="$w"
    for i in $(printf '%s\n' $ids "$new" | awk -F/ '$NF ~ /^[0-9]+$/ && !s[$NF]++ { print $NF }'); do
      _G_PATHS[${#_G_PATHS[@]}]="$_GD/requests/$i"
    done
  else
    for i in "$_GD"/requests/[0-9]*; do [ ! -e "$i" ] || _G_PATHS[${#_G_PATHS[@]}]="$i"; done
  fi
}

# A handed-back landing request is ended `ended=<now> rc=gone by=gate why=<reason>` when
#   row-finished  its record= shows its row published, returned or stalled after its asked=, or
#   holder-gone   it has been nobody's past its window: since left= (else asked=), within= or 1800 s.
_gate_gone() {  # <file> <now> <why>
  _R_ended="$2" _R_rc=gone
  printf 'ended=%s\nrc=gone\nby=gate\nwhy=%s\n' "$2" "$3" >> "$1"
}
_GATE_WINDOW_DEFAULT=1800
_gate_landing_end() {  # <file>, after _gate_read: rc 0 when it was ended here (_R_ended set)
  local now since win why='' row
  _gate_num "$(_res_now)" || return 1
  now="$_G_NUM"
  if [ -n "$_R_landing" ] && [ -n "$_R_record" ] && _gate_num "$_R_asked"; then
    row="${_R_landing##*:}"
    _gate_row_done "$_R_record" "$row" "$_G_NUM" && why=row-finished
  fi
  if [ -z "$why" ]; then
    since="$_R_left"; [ -n "$since" ] || since="$_R_asked"
    _gate_num "$since" || return 1
    since="$_G_NUM"
    win="$_GATE_WINDOW_DEFAULT"; ! _gate_num "$_R_within" || win="$_G_NUM"
    [ "$((now - since))" -gt "$win" ] || return 1
    why=holder-gone
  fi
  _gate_gone "$1" "$now" "$why"
}
# _gate_row_done <record> <row> <asked epoch> — rc 0 when <record> shows <row> finished after <asked>; read once a
# scan, each row= keyed by line.sh `landing_key`.
_gate_row_done() {
  local l ep
  if [ "$_G_DONE_FOR" != "$1" ]; then
    _G_DONE_FOR="$1"; _G_DONE=''
    bionic_need line.sh landing_key && bionic_need reader.sh reader_kept_read && [ -n "${_TIME_ISO_AWK:-}" ] || return 1
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      ep="${l%%$'\t'*}"
      landing_key "${l#*$'\t'}" l
      _G_DONE="${_G_DONE}${l} ${ep}
"
    done <<EOF
$(reader_kept_read "$1" state "$_TIME_ISO_AWK"'
      function at(f,   e) { e = iso2epoch(line_kv(f)); if ((r = line_kv("row")) != "" && e >= 0 && (!(r in last) || e > last[r])) last[r] = e }
      $1 == "row" { at("closed"); at("stalled") } $1 == "pub" { at("at") }
      END { for (r in last) printf "%d\t%s\n", last[r], r }' 2>/dev/null)
EOF
  fi
  [ -n "$_G_DONE" ] || return 1
  printf '%s\n' "$_G_DONE" | awk -v r="$2" -v a="$3" '$1 == r && $2 + 0 > a + 0 { f = 1 } END { exit !f }'
}

# _gate_head [<passed>] — the id the serve order admits next, from the last scan; nothing with none.
_gate_head() {
  printf '%s' "$_G_QUEUE" | awk -v skip=" ${1:-} " '
    NF >= 3 && !index(skip, " " $3 " ") { print ($1 == "whole" ? 0 : ($1 == "landing" ? 1 : 2)), $2, $3 }
    ' | sort -n -k1,1 -k2,2 -k3,3 | awk 'NR == 1 { print $3 }'
}

_gate_reading() {  # the memory reading as a whole number, -1 when unknown
  local r
  r="$(_res_used_pct 2>/dev/null)"
  r="${r%%.*}"
  case "$r" in ''|*[!0-9]*) r=-1 ;; esac
  printf '%s' "$r"
}

_gate_idle() {  # <reading> [<load>] — under the lock, after a scan: the idle file, kept current
  local v='' l=''
  { { read -r v; read -r l; } < "$_GD/idle"; } 2>/dev/null
  if [ "$_G_UNF" -eq 0 ] && [ "$1" -ge 0 ]; then
    v="$1" l="${2:-$l}"; printf '%s\n%s\n' "$v" "$l" > "$_GD/idle"
  fi
  case "$v" in ''|*[!0-9.]*) v=0 ;; esac
  _G_IDLE="$v" _G_IDLE_LOAD="$l"
}

_GATE_FITS_AWK='function fits(r, share) { return r >= 0 && r <= share }'

# gate_usage <reading> — after a scan: the reading, or while something is admitted the larger of it and idle plus
# the memory promises; -1 unknown with nothing admitted.
gate_usage() {
  printf '%s' "$_G_PROM" | awk -F: -v r="${1:--1}" -v idle="${_G_IDLE:-0}" -v unf="${_G_UNF:-0}" '
    NF >= 3 { sm += $1 }
    END {
      u = r; if (unf > 0 || r < 0) { if (idle + sm > u) u = idle + sm }
      if (r < 0 && unf == 0) u = -1
      printf "%d", u
    }'
}

# _gate_faded <now> <busy> [ebb] — after a scan: each admitted promise times max(0, 1 - (now - admitted)
# / 60), what the 1-minute load does not carry yet; whole while a reading is unknown. With ebb, "<busy>|<faded>",
# busy less what requests ended this minute still leave in it, floored at the idle load.
_gate_faded() {
  printf '%s%s' "${_G_PROM:-}" "${3:+${_G_EBB:-}}" | awk -F: -v now="$1" -v busy="$2" -v ebb="${3:-}" -v idle="${_G_IDLE_LOAD:-}" '
    function num(v) { return v ~ /^[0-9]+(\.[0-9]+)?$/ }
    function part(x) { x /= 60; return x > 1 ? 1 : (x < 0 ? 0 : x) }
    $1 == "E" { if (num(busy) && num(now) && num($(NF - 1)) && num($NF)) e += $3 * part($NF - $(NF - 1)) * (1 - part(now - $NF)); next }
    NF >= 3 { s += $2 * (num(busy) && num(now) && num($NF) ? 1 - part(now - $NF) : 1) }
    END {
      if (ebb == "") { printf "%.10g", s + 0; exit }
      b = busy; if (num(busy) && e > 0) { lo = (num(idle) && idle + 0 < busy + 0) ? idle : busy; b = busy - e; b = (b < lo + 0) ? lo : sprintf("%.10g", b) }
      printf "%s|%.10g", b, s + 0
    }'
}

# _gate_decide <id> — under the lock: rc 0 when it admitted <id>; else _G_LOOK (THE TURN).
_gate_decide() {
  local reading h
  _G_LOOK=''
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  [ -z "$_G_PASS" ] || [ "$_G_LASTIN" -lt "$_G_SINCE" ] || _G_PASS=''
  h="$(_gate_head "$_G_PASS")"; _G_HD="$h"
  if [ "$h" != "$1" ] && [ "$_G_UNF" -eq 0 ] && [ -n "$h" ] && _gate_fits "$1" "$reading"; then _G_LOOK="$h"; fi
  _gate_head_put "$h" "$_G_UNF"
  [ "$h" = "$1" ] && [ "$_G_WHOLE" -eq 0 ] && _gate_fits "$1" "$reading" || return 1
  printf 'admitted=%s\npromise=%s\n' "$_G_NOW" "$_G_P" >> "$_GD/requests/$1"
  case "$_G_BUSY" in ''|.|*.*.*|*[!0-9.]*) : ;; *) printf 'load=%s\n' "$_G_BUSY" >> "$_GD/requests/$1" ;; esac
  _gate_head_put "$(_gate_head "$1")" $((_G_UNF + 1))   # so the next looks at its next poll
  return 0
}
_gate_head_put() { printf '%s\n%s\n' "$1" "$2" > "$_GD/head.new" && mv "$_GD/head.new" "$_GD/head"; }

# _gate_fits <id> <reading> — rc 0 when its admission passes the limits now (_G_P, _G_NOW, _G_BUSY).
_gate_fits() {
  local fd
  _gate_read "$_GD/requests/$1" || return 1
  _G_NOW="$(_res_now)"
  IFS='|' read -r _G_BUSY fd <<< "$(_gate_faded "$_G_NOW" "$(_res_load_cores 2>/dev/null)" ebb)"
  [ "$_G_UNF" -gt 0 ] || _gate_idle "$2" "$_G_BUSY"
  _G_P="$(_gate_promise "$_R_key" "$_R_tree" "$_R_kind" "$_R_class" "$_G_BUSY" "$fd")"
  if [ "$_G_UNF" -gt 0 ]; then
    [ "$2" -ge 0 ] && [ "$_R_kind" != whole ] || return 1
  fi
  awk -v r="$2" -v u="$(gate_usage "$2")" -v share="$(gate_share)" -v lim="$(_gate_line)" \
      -v busy="$_G_BUSY" -v f="$fd" -v p="$_G_P" -v unf="$_G_UNF" "$_GATE_FITS_AWK"'
    BEGIN {
      split(p, n, ":"); x = lim - busy - f
      if (r >= 0 && !fits(u, share)) exit 1    # memory, the live reading: the hard limit
      if (unf == 0 && n[2] > x) exit !(x > 0)  # alone, a promise is held to any room left
      if (busy + f + n[2] > lim) exit 1        # processor, the soft limit
      exit 0
    }'
}

# _gate_behind <id> — rc 0 behind another live waiting head with some admitted; rc 2 when it names <id>
_gate_behind() {
  local h='' u=''
  { { read -r h; read -r u; } < "$_GD/head"; } 2>/dev/null
  [ "$h" != "$1" ] || return 2
  case "$h:$u" in :*|*:|*[!0-9:]*) return 1 ;; esac
  [ "$u" -gt 0 ] && _gate_read "$_GD/requests/$h" && [ -z "$_R_admitted$_R_ended" ] && _gate_alive
}

# _gate_enter <kind> <key> <who> [<landing> <within> <record> <class> <run>] — under the lock, _GATE_ID: an admitted
# request held by this process or an ancestor (_GATE_LINEAGE=1, nothing filed), else the same who, key, kind and
# landing's cleared one, else a new number; one never admitted of that who and key, its holder dead, is ended rc=gone.
_gate_enter() {
  local id row max=0 holder tree now hps='' pairs='' i gone='' w=''
  holder="$$:$(_slots_since "$$")"
  _GATE_ID='' _GATE_LINEAGE=0
  for i in "$_GD"/requests/[0-9]*; do
    id="${i##*/}"; case "$id" in *[!0-9]*) continue ;; esac
    [ "$id" -le "$max" ] || max="$id"
  done
  _gate_reach
  _gate_pass ${_G_PATHS[@]+"${_G_PATHS[@]}"}
  _gate_seen
  while IFS= read -r row <&3; do
    _gate_take "$row" || continue
    id="${_G_FILE##*/}"
    if [ -n "$_R_admitted" ]; then
      if [ -z "$_R_ended" ] && _gate_alive; then
        hps="$hps ${_R_holder%%:*}"; pairs="$pairs ${_R_holder%%:*}:$id"
      fi
      continue
    fi
    if [ -z "$_R_ended" ] \
        && [ "$_R_who" = "$3" ] && [ "$_R_key" = "$2" ] && ! _gate_alive; then
      if [ "$_R_holder" != - ]; then
        gone="$gone $id"
      elif [ -z "$_GATE_ID" ] && [ "$_R_kind" = "$1" ]; then
        [ "$_R_landing" != "${4:-}" ] || _GATE_ID="$id"
      fi
    fi
  done 3<<< "$_G_ROWS"
  if [ -n "$gone" ]; then
    now="$(_res_now)"
    for i in $gone; do printf 'ended=%s\nrc=gone\n' "$now" >> "$_GD/requests/$i"; done
  fi
  # shellcheck disable=SC2086  # the holder pids, one word each
  if [ -n "$hps" ] && _gate_ancestor $hps; then
    for i in $pairs; do   # one holder with two live admissions runs under the newer
      [ "${i%%:*}" = "$_G_ANC" ] || continue
      [ -n "$_GATE_ID" ] && [ "$_GATE_LINEAGE" = 1 ] && [ "${i#*:}" -lt "$_GATE_ID" ] && continue
      _GATE_ID="${i#*:}" _GATE_LINEAGE=1
    done
    return 0
  fi
  if [ -n "$_GATE_ID" ]; then
    _gate_holder "$_GATE_ID" "$holder"
    [ -z "${8:-}" ] || printf 'run=%s:%s\n' "$(_res_now)" "$8" >> "$_GD/requests/$_GATE_ID"
    return 0
  fi
  _GATE_ID=$((max + 1))
  _gate_place; tree="$_GATE_TREE"
  [ -n "$tree" ] || tree="$(pwd -P)"
  now="$(_res_now)"
  # A landing's run records its window (its live lease's span, else --within) and its record.
  if [ -n "${4:-}" ]; then
    w="${5:-}"
    if _gate_lease_read "$(_gate_lease_file "$4")" && _gate_lease_state && [ "$_L_state" != spent ] \
        && _gate_num "$_L_span"; then
      w="$_G_NUM"
    fi
  fi
  { printf 'key=%s\nkind=%s\nwho=%s\ntree=%s\nasked=%s\nholder=%s\n' \
      "$2" "$1" "$3" "$tree" "$now" "$holder"
    [ -z "${4:-}" ] || printf 'landing=%s\n' "$4"
    [ -z "$w" ] || printf 'within=%s\n' "$w"
    [ -z "${4:-}" ] || [ -z "${6:-}" ] || printf 'record=%s\n' "$6"
    [ -z "${7:-}" ] || printf 'class=%s\n' "$7"
    [ -z "${8:-}" ] || printf 'run=%s:%s\n' "$now" "$8"
  } > "$_GD/requests/$_GATE_ID"
}

# _gate_believe <id> — under the lock: rc 0 when the admission is this process's; rc 1, _G_LEG=ancestor and _G_HP
# the holder when only its lineage failed.
_gate_believe() {
  local hp
  _G_LEG='' _G_HP=''
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
  _gate_read "$_GD/requests/$1" || return 1
  [ -n "$_R_admitted" ] && [ -z "$_R_ended" ] || return 1
  _gate_alive || return 1
  hp="${_R_holder%%:*}"
  _gate_ancestor "$hp" || { _G_LEG=ancestor _G_HP="$hp"; return 1; }
  return 0
}

# THE ADMISSION CARRIED. An ask carrying BIONIC_GATE_ADMIT asks for the lock until --within ends, then believes it
# or refuses, rc 75, its line kept for gate_refusal.
_GATE_REFUSED_FOR="" _GATE_REFUSED_LINE="" _G_ADMIT_T0=""
_gate_admit() {  # <kind> <key> <within> -> rc 0 believed; 75 refused; 1 ask as any other
  local id="$BIONIC_GATE_ADMIT" rc now leg=''
  _G_ADMIT_T0=''
  if [ "$1" = landing ]; then
    _gate_lock || return 1
    _gate_believe "$id"; rc=$?
    _gate_unlock
    return "$rc"
  fi
  until _gate_lock; do
    now="$(_res_now)"
    if [ -z "$_G_ADMIT_T0" ]; then
      _G_ADMIT_T0="$now"
      echo "gate: admission $id: the gate's lock was not had in its bound; asking for it again" >&2
    fi
    if [ -n "$3" ] && [ "$now" -ge $((_G_ADMIT_T0 + $3)) ]; then leg="the gate's lock was not had within ${3}s"; break; fi
  done
  if [ -z "$leg" ]; then
    _gate_believe "$id"; rc=$?
    _gate_unlock
    [ "$rc" -ne 0 ] || return 0
    [ "$_G_LEG" = ancestor ] || return 1
    case "${_G_WALK#*:}" in
      '') leg="ps answered nothing at the walk's ask ${_G_WALK%%:*}" ;;
      1) leg="the walk reached pid 1 after ${_G_WALK%%:*} parents" ;;
      *) leg="the walk stopped after ${_G_WALK%%:*} parents" ;;
    esac
    leg="its holder ${_G_HP} is not this process (${_GATE_ME:-?}) or an ancestor: $leg"
  else
    case "$id" in ''|*[!0-9]*) return 1 ;; esac
    _gate_read "$_GD/requests/$id" && [ -n "$_R_admitted" ] && [ -z "$_R_ended" ] && _gate_alive || return 1
  fi
  _GATE_REFUSED_FOR="$1 $2"
  _GATE_REFUSED_LINE="bionic: refused at the gate — $1 $2 carries admission $id, admitted and not ended, and cannot confirm it: $leg; a request of its own would wait for its own run to end (nothing ran)"
  return 75
}

_gate_store() {  # sets _GD and makes the store; rc 2, one line, when it cannot be written
  _GD="$(gate_dir)"
  if ! mkdir -p "$_GD/requests" "$_GD/cost" 2>/dev/null || [ ! -w "$_GD/requests" ]; then
    echo "gate: the store $_GD cannot be written" >&2
    return 2
  fi
}

# THE PLACE: who asks. BIONIC_GATE_AGENT, else the `bionic-agent` marker in the tree's own git
# directory, else `main`.
_GATE_PLACED=0 _GATE_COMMON="" _GATE_GITDIR="" _GATE_TREE="" _GATE_AGENT=""
_gate_place() {  # once an ask: _GATE_COMMON, _GATE_GITDIR, _GATE_TREE, empty where git cannot say
  local out
  [ "$_GATE_PLACED" != 1 ] || return 0
  _GATE_PLACED=1 _GATE_COMMON="" _GATE_GITDIR="" _GATE_TREE=""
  _GATE_COMMON="$(_gate_common_dir "$PWD")" || _GATE_COMMON=""
  out="$(git rev-parse --path-format=absolute --git-dir --show-toplevel 2>/dev/null)"
  { IFS= read -r _GATE_GITDIR; IFS= read -r _GATE_TREE; } <<< "$out"
  return 0
}
gate_name() {  # <sid> <agent> -> GATE_NAME, `<sid>:<agent>` as stored: one word, alike in every locale
  local LC_ALL=C
  GATE_NAME="${1:+$1:}${2//[!A-Za-z0-9._+-]/_}"
}
_gate_who() {
  _GATE_AGENT="${BIONIC_GATE_AGENT:-}"
  [ -n "$_GATE_AGENT" ] || _gate_marker
  [ -n "$_GATE_AGENT" ] || _GATE_AGENT=main
  return 0
}
_gate_marker() {  # the marker's name into _GATE_AGENT
  local m=""
  _gate_place
  [ -n "$_GATE_GITDIR" ] && [ "$_GATE_GITDIR" != "$_GATE_COMMON" ] && [ -f "$_GATE_GITDIR/bionic-agent" ] || return 0
  IFS= read -r m < "$_GATE_GITDIR/bionic-agent" || [ -n "$m" ] || return 0
  _GATE_AGENT="$m"
}

# gate_refusal <kind> <key> -> rc 75 and its line when this shell's last such ask was refused (THE ADMISSION
# CARRIED); rc 0 else. The runner reads it for a suite's verdict.
gate_refusal() {
  if [ -n "$_GATE_REFUSED_FOR" ] && [ "$_GATE_REFUSED_FOR" = "${1:-} ${2:-}" ]; then
    printf '%s\n' "$_GATE_REFUSED_LINE"; return 75
  fi
  return 0
}

# THE ORDER: the user's words stop every suite. The newest `order: given|lifted <ISO-UTC> "<words>"`
# of the bound run, else of record/orders.log, decides. gate_order_of <orders.log>, gate_order_plan
# <plan>, gate_order [<root>] -> the open order, `given <ISO-UTC> "<words>"`, rc 0; rc 1 when none.
gate_order_of() {
  [ -f "${1:-}" ] && [ -r "$1" ] || return 1
  awk '
    /^order:[ \t]+(given|lifted)[ \t]/ { last = $0 }
    END {
      if (last !~ /^order:[ \t]+given[ \t]/) exit 1
      sub(/^order:[ \t]+/, "", last); print last
    }' "$1" 2>/dev/null
}
gate_order_plan() {
  [ -f "${1:-}" ] || return 1
  bionic_need proof.sh proof_order_held || return 1
  proof_order_held "$1" 2>/dev/null | awk '
    { k = substr($0, 1, index($0, "=") - 1); v[k] = substr($0, index($0, "=") + 1) }
    END { if (v["order"] != "given") exit 1; printf "given %s \"%s\"\n", v["at"], v["said"] }'
}

_gate_plan() {  # [<root>] -> _G_ROOT and _G_PLAN, the bound run's plan or empty
  local run
  bionic_need root.sh project_root && bionic_need run.sh session_run && bionic_need run.sh docs_root || return 1
  _G_ROOT="${1:-}"; [ -n "$_G_ROOT" ] || _G_ROOT="$(project_root "$PWD")"
  _G_ROOT="$(cd "$_G_ROOT" 2>/dev/null && pwd -P)" || return 1
  run="$(session_run "$_G_ROOT" "${CLAUDE_CODE_SESSION_ID:-}" 2>/dev/null)"
  case "$run" in 'bound-open '*|'fallback '*) _G_PLAN="${run#* }" ;; *) _G_PLAN="" ;; esac
}
gate_order() {
  _gate_plan "${1:-}" || return 1
  [ -z "$_G_PLAN" ] || ! gate_order_plan "$_G_PLAN" || return 0
  gate_order_of "$(docs_root "$_G_ROOT")/record/orders.log"
}

# THE SETTLED HEAD. gate_settled [<root>] -> `<head> <how>`, rc 0, in the working branch's checkout at a head proved
# with no build row open; never for a landing's or whole run's admission or a reviewer's declared run (`gate_mark_held`).
gate_settled() {
  local h k=""
  _gate_plan "${1:-}" && [ -n "$_G_PLAN" ] && bionic_need proof.sh proof_head_state && bionic_need units.sh units_rows || return 1
  [ "$(git -C "$_G_ROOT" symbolic-ref -q HEAD 2>/dev/null)" = "refs/heads/$(plan_working_branch "$_G_PLAN")" ] || return 1
  if [ -n "${BIONIC_GATE_ADMIT:-}" ] && _gate_store 2>/dev/null && _gate_lock; then
    ! _gate_believe "$BIONIC_GATE_ADMIT" || k="$_R_kind"; _gate_unlock
    case "$k" in landing|whole) return 1 ;; esac
  fi
  ! gate_mark_held || return 1
  h="$(proof_branch_head "$_G_PLAN" "$_G_ROOT")" || return 1
  ! gate_build_open "$_G_PLAN" || return 1
  proof_head_state "$_G_PLAN" "$_G_ROOT" "$h" >/dev/null && printf '%s proved, no build row open\n' "$h"
}

gate_build_open() {
  bionic_need units.sh units_rows || return 0
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' -v a="${2:-}" '
    $3 == "build" && $10 != "landed" && $10 != "dropped" { f = 1 } a == "active" && $10 == "active" { f = 1 } END { exit !f }'
}

# THE MARK: the suite wall's word that a reviewer's command runs only suites it declared. BIONIC_GATE_MARK names a
# file only the wall writes under marks/, so the word typed alone admits nothing; it holds for its agent and session
# a day, old marks swept at each put.
_GATE_MARK_KEEP=86400
gate_mark_put() {  # <agent> -> the nonce on stdout, rc 0 · 1 none written
  gate_name "" "${1:-}"
  local agent="$GATE_NAME" sid="${CLAUDE_CODE_SESSION_ID:-}" d n now f at
  [ -n "$agent" ] && [ -n "$sid" ] || return 1
  d="$(gate_dir)/marks"
  mkdir -p "$d" 2>/dev/null && [ -w "$d" ] && [ ! -L "$d" ] || return 1
  n="$(od -An -N12 -tx1 /dev/urandom 2>/dev/null | tr -dc '0-9a-f')"
  [ "${#n}" -eq 24 ] || return 1
  now="$(_res_now)"
  for f in "$d"/*; do
    [ -f "$f" ] || continue
    at="$(sed -n 's/^at=//p' "$f" 2>/dev/null | head -n 1)"
    case "$at" in ''|*[!0-9]*) rm -f "$f" ;; *) [ $((now - at)) -le "$_GATE_MARK_KEEP" ] || rm -f "$f" ;; esac
  done
  ( umask 077; printf 'agent=%s\nsid=%s\nat=%s\n' "$agent" "$sid" "$now" > "$d/$n" ) 2>/dev/null || return 1
  printf '%s\n' "$n"
}
gate_mark_held() {  # -> 0 when BIONIC_GATE_MARK names a mark of BIONIC_GATE_AGENT in this session, younger than a day
  local n="${BIONIC_GATE_MARK:-}" f agent="" sid="" at="" k v
  case "$n" in ''|*[!0-9a-f]*) return 1 ;; esac
  [ "${#n}" -eq 24 ] || return 1
  f="$(gate_dir)/marks/$n"
  [ -f "$f" ] && [ ! -L "$f" ] || return 1
  while IFS='=' read -r k v; do
    case "$k" in agent) agent="$v" ;; sid) sid="$v" ;; at) at="$v" ;; esac
  done < "$f"
  gate_name "" "${BIONIC_GATE_AGENT:-}"
  [ -n "$agent" ] && [ "$agent" = "$GATE_NAME" ] || return 1
  [ -n "$sid" ] && [ "$sid" = "${CLAUDE_CODE_SESSION_ID:-}" ] || return 1
  case "$at" in ''|*[!0-9]*) return 1 ;; esac
  [ $(( $(_res_now) - at )) -le "$_GATE_MARK_KEEP" ]
}

# THE TERM TRAP. A TERM while gate_ask waits is noted; between steps, outside the lock, the request is handed
# back, the caller's disposition restored and TERM sent to itself.
_GATE_TERMED=0 _GATE_TERM_ARMED=0 _GATE_TERM_WAS=""
_gate_term_arm() {  # before gate_ask's wait: TERM noted, the disposition found kept
  local shown me
  _GATE_TERMED=0 _GATE_TERM_ARMED=0 _GATE_TERM_WAS=""
  shown="$(trap -p TERM)"
  case "$shown" in "trap -- '' SIGTERM"|"trap -- '' TERM") return 0 ;; esac
  me=""; ! bionic_need root.sh bionic_id || ! bionic_id || me="${BIONIC_ID%%.*}"
  [ "$me" != "$$" ] || _GATE_TERM_WAS="$shown"
  _GATE_TERM_ARMED=1
  trap '_GATE_TERMED=1' TERM
}
_gate_term_disarm() {  # the TERM disposition _gate_term_arm found, put back
  [ "$_GATE_TERM_ARMED" = 1 ] || return 0
  _GATE_TERM_ARMED=0
  if [ -n "$_GATE_TERM_WAS" ]; then eval "$_GATE_TERM_WAS"; else trap - TERM; fi
}
_gate_term_end() {  # <id> <admitted: 0|1> — give the request back, then die of the TERM
  if [ -n "$1" ]; then
    if [ "$2" = 1 ]; then gate_end "$1" 143 >/dev/null 2>&1 || :
    elif _gate_lock; then _gate_holder "$1" -; _gate_unlock
    fi
    echo "gate: request $1 handed back on TERM; it keeps its turn, ask again" >&2
  fi
  _gate_term_disarm
  bionic_need root.sh bionic_id && bionic_id && kill -TERM "${BIONIC_ID%%.*}" 2>/dev/null
}

# _gate_landing_ok <key> — rc 0 for a landing key (lib/line.sh landing_key_ok).
_gate_landing_ok() {
  bionic_need line.sh landing_key && bionic_need line.sh line_value && landing_key_ok "${1:-}"
}

# THE TURN. A look counts while nothing is admitted and this request has room. From the third in a row naming one
# next, nothing admitted since the first, it is passed over until anything is, on its own evidence: a look since the
# first naming one still waiting and not passed (_gate_mark), a stopped holder, or none in ten units of this asker's
# longest look gap, at least its poll (as the head's: askers share one) and a second, on the gate's clock. A look does
# not count against a whole request: every build puts it first, so one that looks is waiting for room.
_G_PASS='' _G_SINCE=0 _G_AHEAD='' _G_LOOKS=0 _G_FIRST=0 _G_MARK='' _G_GAP=0 _G_UNIT=3
_gate_ahead() {  # <id> <now>: rc 0 when it passed one
  local k a i y why u s
  if [ -z "$_G_LOOK" ] || [ "$_G_LOOK" != "$_G_AHEAD" ] || [ "$_G_LASTIN" -ge "$_G_FIRST" ]; then
    _G_AHEAD="$_G_LOOK" _G_LOOKS=1 _G_FIRST="$2"
    if [ -n "$_G_LOOK" ]; then _gate_mark "$_G_LOOK"; _G_MARK="$_G_MK"; fi
    return 1
  fi
  _G_LOOKS=$((_G_LOOKS + 1))
  [ "$_G_LOOKS" -ge 3 ] || return 1
  _gate_mark "$_G_LOOK"; u=$((_G_GAP > _G_UNIT ? _G_GAP : _G_UNIT))
  s=${_G_HN:+0}; while read -r k a i y; do [ "$i" != "$_G_HN" ] || s=; [ "$k $i" != "whole $_G_LOOK" ] || { s=0; break; }; done <<< "$_G_QUEUE"
  if [ "$_G_MK" != "$_G_MARK" ] && [ -z "$s" ] && case "$_G_PASS " in *" $_G_HN "*) false ;; esac; then
    why='it looked and was not admitted'
  elif _gate_stopped "$_G_HPID"; then why='its asker is stopped'
  elif [ $(($2 - _G_FIRST)) -ge $((10 * u)) ]; then why="no look from it in $((10 * u))s"
  else return 1
  fi
  [ -n "$_G_PASS" ] || _G_SINCE="$_G_FIRST"
  _G_PASS="$_G_PASS $_G_LOOK" _G_AHEAD=''
  printf 'passed=%s\n' "$_G_LOOK" >> "$_GD/requests/$1"
  while read -r k a i y; do [ "$i" != "$_G_LOOK" ] || break; done <<< "$_G_QUEUE"
  echo "gate: request $1 passes request $_G_LOOK ($k $y): untaken for three looks, nothing admitted, room for $1; $why" >&2
}
# _gate_mark <id> — its request read (the scan holds no looks): _G_MK its looks=, else its looked= lines; _G_HPID
_gate_mark() {
  local l n='' c=0 v=''
  _G_HPID='' _G_HN=''
  { while IFS= read -r l || [ -n "$l" ]; do
      case "$l" in looks=*) n="${l#looks=}" ;; looked=*) c=$((c + 1)) v="${l#looked=}" ;; holder=*) _G_HPID="${l#holder=}" ;; named=*) _G_HN="${l#named=}" ;; esac
    done < "$_GD/requests/$1"; } 2>/dev/null
  _G_MK="n$n"; [ -n "$n" ] || _G_MK="$c:$v"
  _G_HPID="${_G_HPID%%:*}"
}
_gate_stopped() {  # <pid> — rc 0 when stopped (ps T or t)
  local s
  case "${1:-}" in ''|*[!0-9]*) return 1 ;; esac
  s="$(ps -o stat= -p "$1" 2>/dev/null)"
  case "${s// /}" in T*|t*) return 0 ;; esac
  return 1
}

_gate_late() { [ -n "$4" ] && awk -v n="$1" -v p="$2" -v d="$(($3 + $4))" 'BEGIN { exit !(n + p > d) }'; }

gate_ask() {
  local kind="${1:-}" key="${2:-}" within='' poll="${BIONIC_GATE_POLL:-2}" start now
  local who='' id='' noted=0 rc land='' rec='' class='' run='' old w b polls=0 every=1 prev='' u
  _GATE_REFUSED_FOR="" _GATE_REFUSED_LINE="" _G_ADMIT_T0="" _G_PASS='' _G_AHEAD='' _G_GAP=0
  u="${poll%%.*}"; case "$u" in ''|*[!0-9]*) u=0 ;; esac
  case "$poll" in *.*[1-9]*) u=$((10#$u + 1)) ;; esac
  _G_UNIT=$((10#$u + 1))   # the poll rounded up, and a second
  if [ "$#" -lt 2 ]; then
    echo "gate: usage: gate_ask <landing|work|follow|whole> <key> [--within <seconds>] [--class <heavy class>]" >&2
    return 2
  fi
  shift 2
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --within) within="${2:-}"; shift 2 2>/dev/null || shift ;;
      --class) class="${2:-}"; shift 2 2>/dev/null || shift ;;
      *) echo "gate: gate_ask: unknown option $1" >&2; return 2 ;;
    esac
  done
  case "$kind" in landing|work|follow|whole) ;; *) echo "gate: kind is landing, work, follow or whole, not '$kind'" >&2; return 2 ;; esac
  case "$within" in *[!0-9]*) echo "gate: --within takes whole seconds, not '$within'" >&2; return 2 ;; esac
  [ -z "$class" ] || _gate_class_heavy "$class" || { echo "gate: --class is not a heavy class: '${class:0:20}'" >&2; return 2; }
  key="${key//$'\n'/ }"
  [ -n "$key" ] || { echo "gate: gate_ask needs a command key" >&2; return 2; }
  _gate_store || return 2

  if [ -n "${BIONIC_GATE_ADMIT:-}" ]; then
    _gate_admit "$kind" "$key" "$within"; rc=$?
    if [ "$rc" -eq 0 ]; then printf '%s\n' "$BIONIC_GATE_ADMIT"; return 0; fi
    if [ "$rc" -eq 75 ]; then printf '%s\n' "$_GATE_REFUSED_LINE" >&2; return 75; fi
  fi
  _GATE_PLACED=0; _gate_who
  gate_name "${CLAUDE_CODE_SESSION_ID:-none}" "$_GATE_AGENT"; who="$GATE_NAME"
  if [ "$kind" = landing ] && [ -n "${BIONIC_GATE_LANDING:-}" ]; then
    if _gate_landing_ok "$BIONIC_GATE_LANDING"; then land="$BIONIC_GATE_LANDING"
    else echo "gate: BIONIC_GATE_LANDING='${BIONIC_GATE_LANDING:0:40}' is not a landing key; the request names none" >&2
    fi
  fi
  if [ -n "$land" ]; then
    case "${BIONIC_GATE_RECORD:-}" in *$'\n'*|*$'\r'*) ;; *) rec="${BIONIC_GATE_RECORD:-}" ;; esac
  fi

  case "${BIONIC_GATE_RUN:-}" in *$'\n'*|*$'\r'*) ;; *) run="${BIONIC_GATE_RUN:-}" ;; esac

  start="$_G_ADMIT_T0"; [ -n "$start" ] || start="$(_res_now)"
  _gate_term_arm
  # Named: a look each poll; behind: none; else one poll in N (waiting less the head), phased by id.
  while :; do
    # A wait rests on its store and, once entered, on its own request in it: with either gone no pass can admit it,
    # so it ends as a store it cannot use, read with no program started.
    if [ ! -e "$_GD/requests/${id:-.}" ]; then
      _gate_term_disarm
      echo "gate: request ${id:-?} ($kind $key) ends its wait: the store $_GD or its request in it is gone" >&2
      return 2
    fi
    b=2; [ -z "$id" ] || { _gate_behind "$id"; b=$?; }
    polls=$((polls + 1))
    # Unlocked, so an append: gate_end --by appends too.
    if [ "$b" -eq 0 ] || { [ "$b" -eq 1 ] && [ $(((polls + 10#$id) % every)) -ne 0 ]; }; then
      now="$(_res_now)"
      _gate_late "$now" "$poll" "$start" "$within" || printf 'looked=%s\n' "$now" >> "$_GD/requests/$id"
    elif _gate_lock; then
      old="$id"
      if [ -z "$id" ]; then
        _gate_enter "$kind" "$key" "$who" "$land" "$within" "$rec" "$class" "$run"
        if [ "$_GATE_LINEAGE" = 1 ]; then _gate_unlock; _gate_term_disarm; printf '%s\n' "$_GATE_ID"; return 0; fi
        id="$_GATE_ID"
      fi
      now="$(_res_now)"
      [ -z "$prev" ] || [ $((now - prev)) -le "$_G_GAP" ] || _G_GAP=$((now - prev)); prev="$now"
      if [ -n "$old" ] && _gate_behind "$id"; then rc=1
      else
        _gate_decide "$id"; rc=$?
        [ "$rc" -eq 0 ] || ! _gate_ahead "$id" "$now" || { _gate_decide "$id"; rc=$?; }
        every=$((_G_WAIT > 2 ? _G_WAIT - 1 : 1))
      fi
      [ "$rc" -ne 0 ] || { _gate_cpu; printf 'cpu0=%s\n' "$_G_CPU" >> "$_GD/requests/$id"; }
      w="$now"; [ "$rc" -ne 0 ] && ! _gate_late "$now" "$poll" "$start" "$within" || w=''
      _gate_fold "$id" "$w" '' "$_G_HD"
      _gate_unlock
      if [ "$rc" -eq 0 ]; then
        if [ "$_GATE_TERMED" = 1 ]; then _gate_term_end "$id" 1; return 143; fi
        _gate_term_disarm; printf '%s\n' "$id"; return 0
      fi
    fi
    if [ "$_GATE_TERMED" = 1 ]; then _gate_term_end "$id" 0; return 143; fi
    now="$(_res_now)"
    if _gate_late "$now" "$poll" "$start" "$within"; then
      [ -z "$id" ] || { _gate_lock; _gate_holder "$id" -; _gate_unlock; }
      _gate_term_disarm
      echo "gate: request ${id:-?} not admitted within ${within}s; it keeps its turn, ask again" >&2
      return 75
    fi
    if [ "$noted" -eq 0 ]; then
      echo "gate: request ${id:-?} ($kind $key) waits for its turn and room" >&2
      noted=1
    fi
    sleep "$poll"
    if [ "$_GATE_TERMED" = 1 ]; then _gate_term_end "$id" 0; return 143; fi
  done
}

# _gate_cpu — in the calling shell: _G_CPU, the children's seconds that shell has reaped (`times`).
_gate_cpu() {
  times > "$_GD/lock/times" 2>/dev/null
  _G_CPU="$(awk 'NR == 2 { for (i = 1; i <= 2; i++) { x = $i; gsub(",", ".", x); split(x, a, "m"); sub(/s$/, "", a[2]); cpu += a[1] * 60 + a[2] } }
    END { printf "%.2f\n", cpu }' "$_GD/lock/times" 2>/dev/null)"
}

# gate_end runs in the holder's own shell, never inside `$( )`, so `times` reads the run.
gate_end() {
  local id="${1:-}" rc="${2:-}" f now secs reading cf ld cores blob='' by='' why='-' own='' pk rec='' pass=''
  case "$id,$rc" in ,*|*,|*,*,*|*[!0-9,]*) echo "gate: usage: gate_end <id> <rc> [--by <sid> [--why <reason>]]" >&2; return 2 ;; esac
  shift 2
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --by) by="${2:-}"; shift 2 2>/dev/null || shift ;;
      --why) why="${2:-}"; shift 2 2>/dev/null || shift ;;
      *) echo "gate: gate_end: unknown option $1" >&2; return 2 ;;
    esac
  done
  case "$by$why" in *$'\n'*|*$'\r'*) echo "gate: gate_end: --by and --why take one line each" >&2; return 2 ;; esac
  if [ -z "$by" ] && [ "$why" != - ]; then
    echo "gate: gate_end: --why is said with --by (who stopped it)" >&2; return 2
  fi
  _gate_store || return 2
  f="$_GD/requests/$id"
  [ -f "$f" ] || { echo "gate: no request $id" >&2; return 2; }
  until _gate_lock; do
    [ -w "$_GD" ] && [ -f "$f" ] || { echo "gate: no request $id" >&2; return 2; }
  done
  _gate_read "$f"
  if [ -z "$_R_admitted" ] && [ -z "$by" ]; then
    _gate_unlock; echo "gate: request $id was never admitted" >&2; return 2
  fi
  if [ -n "$_R_ended" ]; then _gate_unlock; return 0; fi
  [ "$_R_kind" = whole ] || [ -z "$_R_admitted" ] || own="$_R_promise:$_R_admitted"
  now="$(_res_now)"
  if [ -n "$by" ]; then
    # stop-run's end: a stopped run's seconds measure the stop, so none are recorded.
    printf 'ended=%s\nrc=%s\nby=%s\nwhy=%s\n' "$now" "$rc" "$by" "$why" >> "$f"
    secs=0
  else
    pk="$(_gate_project "$_R_tree")"; cf="$(_gate_cost_file "$_R_key" "$pk")"
    secs=$((now - _R_admitted)); [ "$secs" -ge 0 ] || secs=0
    printf 'ended=%s\nrc=%s\n' "$now" "$rc" >> "$f"
  fi
  # Its cores: the children's seconds since cpu0= per second, 0.1 to the machine's cores; none for a whole request,
  # whose cores are many files' and would raise the middle that stands for one.
  if [ "$secs" -gt 0 ]; then
    case "$_R_load" in ''|.|*.*.*|*[!0-9.]*) ld='' ;; *) ld="$_R_load" ;; esac
    _gate_cpu
    cores="$(awk -v u="$_G_CPU" -v u0="$_R_cpu0" -v s="$secs" -v c="$(_res_cores)" \
      'BEGIN { k = (u - u0) / s; if (c + 0 >= 1 && k > c + 0) k = c + 0; if (k < 0.1) k = 0.1; printf "%g\n", int(k * 100 + 0.5) / 100 }')"
    [ "$_R_kind" != whole ] || cores=''
    case "$_R_key" in */*) blob="$_R_tree/$_R_key" ;; *) blob="$_R_tree/tests/$_R_key" ;; esac
    if [ -f "$blob" ]; then blob="$(git hash-object -- "$blob" 2>/dev/null)"; else blob=''; fi
    if [ -n "$blob" ] && [ "$_R_kind" != whole ]; then
      rec="$(awk -F: -v b="$blob" -v o="$((now - _GATE_KEEP_DEFAULT))" '$5 == b { r = ($6 + 0 > 0 && $7 + 0 >= o ? $6 ":" $7 : "") }
        END { print r }' "$(_gate_cost_file "$_R_key" "$(_gate_cost_home "$_R_key" "$pk")")" 2>/dev/null)"
      if [ "$rc" -eq 0 ]; then   # a failed run may stop early
        [ -z "$rec" ] || pass="$_R_admitted ${rec%%:*} $secs"
        [ -n "$rec" ] && [ "$secs" -gt "${rec%%:*}" ] || rec="$secs:$now"
      fi
    fi
    { cat "$cf" 2>/dev/null
      printf '%s:%s:%s:%s%s\n' "$secs" "$now" "$ld" "$cores" "${blob:+:$blob${rec:+:$rec}}"
    } | awk -F: '{ l[++n] = $0; g[n] = $5 } END { for (i = n; i >= 1; i--) { if (!(g[i] in c)) { if (k++ >= 8) continue }
        if (c[g[i]]++ < 3) keep[i] = 1 }; for (i = 1; i <= n; i++) if (keep[i]) print l[i] }' \
      > "$_GD/cost/.new.$id" && mv "$_GD/cost/.new.$id" "$cf"
  fi
  reading="$(_gate_reading)"
  _gate_scan
  [ "$_G_UNF" -gt 0 ] || _gate_head_put "$(_gate_head)" 0
  [ -z "$own" ] || _gate_ratio "$own"
  _gate_factor_put
  # shellcheck disable=SC2086  # three words
  [ -z "$pass" ] || _gate_line_put $pass
  _gate_idle "$reading"
  _gate_unlock
  return 0
}

gate_state() {
  local reading share used room load promised
  _gate_scanned || return
  reading="$_G_READING"
  share="$(gate_share)"
  used="$(gate_usage "$reading")"
  room="$(_gate_room_line "$reading" 0)"
  load="${room#* load=}"; load="${load%% *}"
  promised="${room#* promised=}"; promised="${promised%% *}"
  printf 'share=%s reserve=%s used=%s admitted=%s waiting=%s landing-waiting=%s load=%s promised=%s\n' \
    "$share" "$(gate_reserve)" "$used" "$_G_UNF" "$_G_WAIT" "$_G_LWAIT" "$load" "$promised"
}

gate_idle() {
  GATE_BUSY="$(awk -v u="${1-$(_res_busy_cores)}" -v n="${2-$(_res_running)}" -v c="$(_gate_cores)" -v s="$(_gate_share_cores)" 'BEGIN {
    if (u !~ /^[0-9]+(\.[0-9]+)?$/) print "the load cannot be read"
    else { left = c - s < 1 ? 1 : c - s
      if (u > left) printf "%.1f cores are in use where %.1f are left beside it; the most: %s", u, left, n } }')"
  [ -z "$GATE_BUSY" ]
}

# gate_watch -> `<from> <to> <cores | -> <programs>` a line, end to end, while its shell lives. Bash 5.
gate_watch() {
  local a c
  while kill -0 "$$" 2>/dev/null; do
    a="$EPOCHREALTIME"; c="${BIONIC_PROBE_BUSY_CORES:-$(_res_busy_measure)}"
    [ "${EPOCHREALTIME%.*}" -gt "${a%.*}" ] || sleep 0.1 
    echo "$a $EPOCHREALTIME ${c:--} $(_res_running)"
  done
}

# gate_watched <readings> <start> <end> <settled> <processor seconds> -> gate_idle, the run's own use taken off
gate_watched() {
  local r
  r="$(awk -v s="$2" -v e="$3" -v d="$4" -v u="$5" '
    { b += $2 <= s; z += $1 >= d }
    d - e > 0.2 && $1 < d && $1 + $2 >= 2 * e { next }
    { o = ($2 < e ? $2 : e) - ($1 > s ? $1 : s); c = $3 - (o > 0 ? u / (e - s) * o / ($2 - $1) : 0)
      if ($3 == "-") bad = 1
      if (c > m || m == "") { m = c; $1 = $2 = $3 = ""; n = substr($0, 4) } }
    END { if (b && z && !bad) printf "%.2f %s", m, n }' "$1")"
  gate_idle "${r%% *}" "${r#* }"
}

# THE WRITER'S PROMISE: the cores a writer is held until it lands or stops, since its tests come late: the middle of this
# run's cost/landed, else of earlier runs' here, else half the room, so two work. A stopped agent's runs measure no
# task.
_GATE_WRITER_AWK="$_GATE_PICK_AWK"'
  function docs(p) { return match(p, /.*\/plans\//) ? substr(p, 1, RLENGTH) : p }
  function middle(a, n) { sortv(a, n); return median(a, n) }
  function writer(   l, p, q, m, e, own, old) {   # 0 unknown
    if (ENVIRON["GATE_PLAN"] == "") return 0
    while ((getline l < ENVIRON["GATE_LANDED"]) > 0) {
      if (split(l, q, " ") < 5 || q[1] + 0 <= 0) continue
      p = l; sub(/^[^ ]+ [^ ]+ [^ ]+ [^ ]+ /, "", p)
      if (p == ENVIRON["GATE_PLAN"]) own[++m] = q[1] + 0
      else if (docs(p) == docs(ENVIRON["GATE_PLAN"])) old[++e] = q[1] + 0
    }
    return m ? middle(own, m) : (e ? middle(old, e) : 0)
  }
'
_gate_plan_key() {
  case "${1:-}" in */*) printf '%s/%s' "$(cd "${1%/*}" 2>/dev/null && pwd -P)" "${1##*/}" ;; esac
}

# gate_landed <plan> <sid>:<agent> — keeps its test runs' promised core-seconds over the seconds one or more ran; rc 1 when
# they cannot be written, rc 0 with nothing kept when it ran none. No lock: a landing never waits on the gate.
gate_landed() {
  local f got
  _GD="$(gate_dir)"; f="$_GD/cost/landed"
  _gate_pass "$_GD"/requests/[0-9]*
  gate_name "${2%%:*}" "${2#*:}"
  got="$(printf '%s\n' "$_G_ROWS" | GATE_WHO="$GATE_NAME" awk -F'\037' '$3 == "work" && $4 == ENVIRON["GATE_WHO"] && $8 != "" && $10 + 0 > $8 + 0 {
      split($9, p, ":"); print $8 + 0, $10 + 0, p[2] }' | sort -n \
    | awk '{ c += $3 * ($2 - $1); if ($1 < e) $1 = e; if ($2 > $1) { s += $2 - $1; e = $2 } } END { if (c > 0) printf "%.2f %d", c / s, s }')"
  [ -n "$got" ] || return 0
  { tail -n 99 "$f" 2>/dev/null; printf '%s %s %s %s\n' "$got" "$(_res_now)" "${GATE_NAME#*:}" "$(_gate_plan_key "$1")"; } 2>/dev/null > "$f.new" \
    && mv "$f.new" "$f"
} 2>/dev/null

# gate_owed <plan> [<sid>:<agent>]... -> the writers' promises, less their admitted runs
gate_owed() {
  local plan="$1" row runs='' w=' ' n
  shift
  [ "$#" -gt 0 ] || { printf 0; return 0; }
  for n in "$@"; do gate_name "${n%%:*}" "${n#*:}"; w="$w$GATE_NAME "; done
  _GD="$(gate_dir)"
  _gate_pass "$_GD"/requests/[0-9]*
  while IFS= read -r row; do
    _gate_take "$row" && [ -n "$_R_admitted" ] && [ -z "$_R_ended" ] || continue
    case "$w" in *" $_R_who "*) ! _gate_open || runs="$runs$_R_who $_R_promise"$'\n' ;; esac
  done <<< "$_G_ROWS"
  [ -n "$runs" ] || { printf '%s' "$#"; return 0; }
  printf '%s' "$runs" | GATE_PLAN="$(_gate_plan_key "$plan")" GATE_LANDED="$_GD/cost/landed" awk -v n="$#" "$_GATE_WRITER_AWK"'
    { split($2, p, ":"); r[$1] += p[2] }
    END { if ((m = writer()) > 0) for (k in r) n -= (r[k] < m ? r[k] / m : 1); printf "%.10g", n }'
}

# _gate_room_line <reading> <owed> [<plan>] — after a scan: the room line, rc 0 for room; promised: the faded and <owed>
_gate_room_line() {
  local b1 b5
  b1="$(_res_load_cores 2>/dev/null)"; b5="$(_res_busy_cores_5m 2>/dev/null)"
  GATE_PLAN="$(_gate_plan_key "${3:-}")" GATE_LANDED="$_GD/cost/landed" \
  awk -v r="$1" -v owed="$2" -v b1="${b1:--1}" -v b5="${b5:--1}" -v f="$(_gate_faded "$(_res_now)" "$b1")" \
      -v share="$(gate_share)" -v lim="$(_gate_line)" -v cores="$(_res_cores)" -v waited="$_G_WAITED" -v ran="$_G_RAN" \
      -v unf="$_G_UNF" -v wait="$_G_WAIT" -v used="$(gate_usage "$1")" "$_GATE_FITS_AWK$_GATE_WRITER_AWK"'
    function known(v) { return v ~ /^[0-9]+(\.[0-9]+)?$/ }
    BEGIN {
      most = writer()
      if (!most) {
        top = known(b1) ? b1 + 0 : 0; if (known(b5) && b5 + 0 > top) top = b5 + 0
        most = int((lim - top - f) * 50 + 1e-6) / 100; if (most < 1) most = 1
      }
      for (k = split(owed, o, " "); k > 0; k--) n += o[k]
      owed = n + 0; prom = f + owed * most
      quiet = (unf == 0 && owed == 0)
      room = 1
      if (!known(b1) || !known(b5) || r < 0) { if (!quiet) room = 0 }
      if (known(b1)) { if (b1 + prom + most > lim + 1e-6) room = 0 }
      if (known(b5)) { if (b5 + prom + most > lim + 1e-6) room = 0 }
      if (r >= 0 && !fits(used, share)) room = 0
      if (waited + 0 > ran + 0) room = 0
      printf "room=%s load=%s/%s cores=%d promised=%g waiting=%d waited=%d ran=%d\n", (room ? "yes" : "no"), b1, b5, cores, prom, wait, waited, ran
      exit !room
    }'
}

# gate_room [--plan <plan>] [--owed <n>]... — may one more writer start beside <n> promises? One line, rc 0 for yes; its
# own promise is in the answer, not in `promised=`.
gate_room() {
  local owed='' reading plan=''
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --plan) plan="${2:-}"; shift 2 2>/dev/null || shift ;;
      --owed) case "${2:-}" in ''|.*|*.|*.*.*|*[!0-9.]*) echo "gate: --owed takes a number, not '${2:-}'" >&2; return 2 ;; esac
        owed="$owed $2"; shift 2 2>/dev/null || shift ;;
      *) echo "gate: usage: gate_room [--plan <plan>] [--owed <n>]..." >&2; return 2 ;;
    esac
  done
  _gate_scanned || return
  reading="$_G_READING"
  _gate_room_line "$reading" "$owed" "$plan"
}

# THE LEASE: a landing's place in line, held by its carrier from its first ask until it publishes, is returned or
# stalls; spent once the carrier dies, then removed.

_gate_lease_file() {  # <landing> -> its lease file under the loaded store
  printf '%s/leases/%s.lease\n' "$_GD" "${1//\//%}"
}

_gate_lease_read() {  # <file> — sets _L_<field> from its lines (a later line wins); rc 1 unreadable
  local l
  _L_landing='' _L_carrier='' _L_first='' _L_seq='' _L_span=''
  [ -f "$1" ] && [ -r "$1" ] || return 1
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in
      landing=*) _L_landing="${l#landing=}" ;;
      carrier=*) _L_carrier="${l#carrier=}" ;;
      first=*) _L_first="${l#first=}" ;;
      seq=*) _L_seq="${l#seq=}" ;;
      span=*) _L_span="${l#span=}" ;;
    esac
  done < "$1"
}

# _gate_lease_state — after _gate_lease_read: _L_state is held or spent (above).
_gate_lease_state() {
  _L_state=spent
  _gate_landing_ok "$_L_landing" && _gate_num "$_L_first" && _gate_num "$_L_seq" || return 0
  case "$_L_carrier" in
    *:*) alive_run "${_L_carrier%%:*}" "${_L_carrier#*:}" && _L_state=held ;;
  esac
  return 0
}

# _gate_lease_carrier <carrier> — rc 0, _G_CARRIER `<pid>:<start>`; a bare pid takes its start now.
_gate_lease_carrier() {
  local p="${1%%:*}"
  _G_CARRIER=''
  case "${1:-}" in *$'\n'*|*$'\r'*) return 1 ;; esac
  case "$p" in ''|*[!0-9]*) return 1 ;; esac
  case "$1" in
    *:*) _G_CARRIER="$1" ;;
    *) _G_CARRIER="$1:$(_slots_since "$1")" ;;
  esac
}

# _gate_lease_put <landing> <carrier> <first> <seq> <span> — under the lock, by one rename.
_gate_lease_put() {
  local f
  f="$(_gate_lease_file "$1")"
  bionic_need root.sh bionic_new && bionic_new "$f.tmp" || return 1
  printf 'landing=%s\ncarrier=%s\nfirst=%s\nseq=%s\nspan=%s\n' "$1" "$2" "$3" "$4" "$5" >| "$BIONIC_NEW" && mv "$BIONIC_NEW" "$f" || { rm -f "$BIONIC_NEW"; return 1; }
}

# _gate_lease_args <verb> <landing> <carrier> — the shared checks; rc 2 with a usage line.
_gate_lease_args() {
  if ! _gate_landing_ok "${2:-}"; then
    echo "gate: usage: $1 <landing key> <carrier pid[:start]>" >&2; return 2
  fi
  _G_CARRIER=''
  if [ -n "${3:-}" ] && ! _gate_lease_carrier "$3"; then
    echo "gate: $1: '${3:0:40}' is not a carrier (<pid> or <pid>:<start>)" >&2; return 2
  fi
  _gate_store || return 2
  mkdir -p "$_GD/leases" 2>/dev/null && [ -w "$_GD/leases" ] || {
    echo "gate: the store $_GD/leases cannot be written" >&2; return 2; }
}

# gate_landing_open <landing> <carrier> — prints the lease's age `<first>:<seq>`: a held lease's, else now and the
# counter's next seq, never repeated.
gate_landing_open() {
  local f now first='' seq='' n rc
  [ "$#" -eq 2 ] && [ -n "${2:-}" ] || { echo "gate: usage: gate_landing_open <landing key> <carrier pid[:start]>" >&2; return 2; }
  _gate_lease_args gate_landing_open "$1" "$2" || return 2
  _gate_held || return 1
  if _gate_lease_read "$(_gate_lease_file "$1")" && _gate_lease_state && [ "$_L_state" != spent ]; then
    first="$_L_first" seq="$_L_seq"
  fi
  if [ -z "$seq" ]; then
    now="$(_res_now)"; _gate_num "$now" || now=0
    n=0
    { read -r n < "$_GD/leases/seq"; } 2>/dev/null
    _gate_num "$n" && n="$_G_NUM" || n=0
    for f in "$_GD"/leases/*.lease; do   # a store written before the counter: past every seq on file
      _gate_lease_read "$f" && _gate_num "$_L_seq" || continue
      [ "$_G_NUM" -le "$n" ] || n="$_G_NUM"
    done
    first="$now" seq=$((n + 1))
    if bionic_need root.sh bionic_new && bionic_new "$_GD/leases/seq.tmp"; then
      printf '%s\n' "$seq" >| "$BIONIC_NEW" && mv "$BIONIC_NEW" "$_GD/leases/seq" || rm -f "$BIONIC_NEW"
    fi
  fi
  _gate_lease_put "$1" "$_G_CARRIER" "$first" "$seq" "$_GATE_KEEP_DEFAULT"; rc=$?
  _gate_unlock
  [ "$rc" -eq 0 ] || return 2
  printf '%s:%s\n' "$first" "$seq"
}

# gate_landing_close <landing> [<carrier>] — removes the lease; with <carrier>, only while it holds it (else
# rc 1). Nothing on file is rc 0.
gate_landing_close() {
  local f rc=0
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] || { echo "gate: usage: gate_landing_close <landing key> [<carrier pid[:start]>]" >&2; return 2; }
  _gate_lease_args gate_landing_close "$1" "${2:-}" || return 2
  _gate_held || return 1
  f="$(_gate_lease_file "$1")"
  if _gate_lease_read "$f"; then
    if [ -z "$_G_CARRIER" ] || [ "$_L_carrier" = "$_G_CARRIER" ]; then rm -f "$f" || rc=2
    else rc=1
    fi
  fi
  _gate_unlock
  return "$rc"
}

# THE WIDTH ASK. gate_width_ask <landing> — how many runners <landing> may start now (rc 2 usage or store, 1 the
# lock): the admission rule in turn over the faded promises and one promise a waiting landing request, whatever else
# is active; none beside a whole run, or with memory over the share or unknown.
gate_width_ask() {
  local out
  if [ "$#" -ne 1 ] || ! _gate_landing_ok "${1:-}"; then
    echo "gate: usage: gate_width_ask <landing key>" >&2
    return 2
  fi
  out="$(_gate_width "$1")" || return $?
  printf '%s\n' "${out%% *}"
}

# _gate_width <landing> — "<answer> - <held>" (the middle kept for the readers), rc 0; rc 2 the store, rc 1 the lock.
_gate_width() {
  local land="$1" reading busy fd
  _gate_scanned || return
  reading="$_G_READING"
  IFS='|' read -r busy fd <<< "$(_gate_faded "$(_res_now)" "$(_res_load_cores 2>/dev/null)" ebb)"
  printf '%s' "$_G_LAND" | awk -v land="$land" \
      -v p="$(_gate_cores_for landing)" -v r="$reading" -v u="$(gate_usage "$reading")" \
      -v share="$(gate_share)" -v lim="$(_gate_line)" -v busy="$busy" -v f="$fd" \
      -v whole="$_G_WHOLE" -v lwait="$_G_LWAIT" "$_GATE_FITS_AWK"'
    $1 == "L" { if ($2 == land && $5 == 1) held++; next }
    END {
      n = 0; p += 0
      if (!whole && r >= 0 && fits(u, share) && p > 0) {
        s = f + lwait * p
        while (busy + s + p <= lim) { n++; s += p }
      }
      print n, "-", held + 0
    }'
}

# gate_ask_into <idfile> <gate_ask args…> — gate_ask in this shell (for gate_end's `times`), id in GATE_ASK_ID.
GATE_ASK_ID=""; GATE_ASK_FILE=""
gate_ask_into() {
  local _gaf="$1" _gar
  shift
  GATE_ASK_ID=""; GATE_ASK_FILE="$_gaf"
  gate_ask "$@" > "$_gaf"; _gar=$?
  { read -r GATE_ASK_ID < "$_gaf"; } 2>/dev/null
  rm -f "$_gaf"; GATE_ASK_FILE=""
  return "$_gar"
}

# gate_ask_here <prefix> <gate_ask args…> — gate_ask_into over a mktemp file, else in `$( )`.
gate_ask_here() {
  local _gap="$1" _gaf
  shift
  if _gaf="$(mktemp "${TMPDIR:-/tmp}/$_gap.XXXXXX" 2>/dev/null)"; then gate_ask_into "$_gaf" "$@"; return; fi
  GATE_ASK_ID="$(gate_ask "$@")"
}

# gate_asked — `gate_name`'s names on stdin: prints each with an open request, rc 0 if any; no lock or change.
gate_asked() {
  local names row nm open='
' hit=1
  _GD="$(gate_dir)"
  names="$(cat)"
  _gate_pass "$_GD"/requests/[0-9]*
  [ -n "$_G_ROWS" ] || return 1
  while IFS= read -r row; do
    _gate_take "$row" && [ -n "$_R_who" ] && [ -z "$_R_ended" ] || continue
    if _gate_open; then open="${open}${_R_who}
"; fi
  done <<< "$_G_ROWS"
  while IFS= read -r nm; do
    [ -n "$nm" ] || continue
    case "$open" in *"
$nm
"*) printf '%s\n' "$nm"; hit=0 ;; esac
  done <<< "$names"
  return $hit
}

gate_run_times() {
  [ -n "${1:-}" ] || { echo "gate: usage: gate_run_times <run>" >&2; return 2; }
  set -- "$1" "$(gate_dir)"/requests/[0-9]*
  [ -e "$2" ] || return 1
  GATE_RUN_WANT="$1" awk '
    BEGIN { want = ENVIRON["GATE_RUN_WANT"] }
    function fold() { if (f != "" && r == want) { n++; if (t < a || n == 1) a = t; if (d == "") u = 1; else if (d + 0 > m) m = d + 0 } }
    FNR == 1 { fold(); f = FILENAME; r = ""; t = ""; d = "" }
    /^run=/ { t = substr($0, 5); r = t; sub(/^[^:]*:/, "", r); sub(/:.*/, "", t); t += 0 }
    /^admitted=/ { d = substr($0, 10) }
    END { fold(); if (!n) exit 1; printf "asked=%d", a; if (!u) printf " admitted=%d", m; print "" }' "${@:2}" 2>/dev/null
}

# gate_list — a line a request, lowest id first:
#   <id> <waiting|admitted|ended|killed|gone> kind=<k> asked=<e> admitted=<e|-> ended=<e|-> rc=<n|-> key=<key>
# The state is `_gate_open`'s, dying listed as killed; it only reads.
gate_list() {
  local row id st
  _gate_store || return 2
  _gate_held || return 1
  _gate_pass "$_GD"/requests/[0-9]*
  while IFS= read -r row; do
    _gate_take "$row" || continue
    id="${_G_FILE##*/}"
    case "$id" in *[!0-9]*) continue ;; esac
    _gate_open || :
    case "$_R_state" in dying) st=killed ;; *) st="$_R_state" ;; esac
    printf '%s %s kind=%s asked=%s admitted=%s ended=%s rc=%s key=%s\n' "$id" "$st" "$_R_kind" \
      "${_R_asked:--}" "${_R_admitted:--}" "${_R_ended:--}" "${_R_rc:--}" "$_R_key"
  done <<< "$_G_ROWS" | sort -n -k1,1
  _gate_unlock
}
