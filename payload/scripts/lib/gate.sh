# payload/scripts/lib/gate.sh — ONE GATE: every heavy command asks it, and it admits on the
# machine's present reading, assuming one core a command (wave-33 T1; Δ10) (epic-23
# wave-28-finished-work-lands, T2; REQ-2, REQ-4, REQ-7; spec D10, D11, D12; ADR-046).
#
# WHY IT EXISTS. The place count of lib/slots.sh was sized once from the machine and its
# waiters had no order: wave-27 ran eight writers on a machine that carries four suites, and a
# caller that timed out started again from the back. Here a request is a number the gate holds.
# Its turn survives the call that asked, and nothing is admitted on a reading that has not yet
# seen what the gate already promised.
#
# THE STORE. `${BIONIC_GATE_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate}`, one per
# machine, holding:
#
#   requests/<id>  one file per request, <id> a whole number: the highest number present plus one
#                  (so after a prune takes the highest away, the next ask may take it again;
#                  a live request is never pruned, so a number in use is never given twice). Lines:
#                    key=<command key>  kind=<landing|work|whole>  who=<session id>:<agent>
#                    tree=<abs path>  asked=<epoch>  holder=<pid>:<start>
#                  and, on a landing's run asked with BIONIC_GATE_LANDING=<landing> set,
#                  landing=<landing>, the landing it belongs to (wave-38 T5; D22: THE WIDTH ASK),
#                  and with it within=<seconds>, the row's window (its lease's span, else the ask's
#                  --within), and record=<path>, its landing record (BIONIC_GATE_RECORD) (wave-38 T31)
#                  handed back (holder=-), left=<epoch>, when (wave-38 T31)
#                  class=<browser|compile>, the class the ask named (--class), which sets its prior
#                  then, once admitted, admitted=<epoch> promise=<mem pct>:<cores>:<seconds>
#                  and load=<busy cores>, the 1-minute reading it was admitted on (wave-39 T8; D11),
#                  and cpu0=<seconds>, the processor seconds the asking shell had reaped by then,
#                  and once ended, ended=<epoch> rc=<n> (rc=137 when the gate found it killed;
#                  rc=gone when its holder died before it was admitted, written at its who's next
#                  ask for the key), and by=<sid> why=<reason> when stop-run ended it (D8).
#                  A request returned 75 holds holder=-, nobody's. A line the gate does not know
#                  (a 1.15.0 request's peak=, anything newer) is ignored, so a later bionic may
#                  add one.
#   cost/<project>%<key>
#                  the key's recent DURATIONS, the only history the gate keeps (wave-33 T1; D4 as
#                  amended, Δ10; AC-8.6): at most three lines, newest last, <seconds>:<epoch>, and
#                  since wave-39 T8 (D11) <seconds>:<epoch>:<load>, the load its run was admitted under,
#                  which `_gate_seconds` scales the promise by (a line with no load scales by 1), and
#                  now <seconds>:<epoch>:<load>:<cores>, the cores the run measured (`gate_end`; the
#                  load empty when unknown), which `_gate_cost_cores` reads and older readers ignore. A
#                  `/` in the key is written `%` in the file's name. <project> is the asking
#                  checkout's project key (`_gate_project`), so two projects' runs of one command
#                  keep separate durations. A file with no project key, which 1.15.0 and before
#                  wrote (<mem>:<cores>:<seconds>:<epoch>[:whole]), is read for its seconds only,
#                  for a key that has no keyed file, and is never written, moved or removed
#   leases/<landing>.lease
#                  one file per landing whose carrier holds its place in line (wave-38 T30; D22;
#                  THE LEASE, below), a `/` in the landing written `%`. Lines:
#                    landing=<landing>  carrier=<pid>:<start>
#                    first=<epoch>  the first-ask instant, kept across the landing's re-entries
#                    seq=<n>  the order leases were opened in, ties of first broken by it
#                    span=<seconds>  the window a landing's run records (within=)
#                  and leases/seq, the last seq given: a counter, so no seq is given twice
#   idle           the memory reading taken the last time nothing admitted was unfinished
#   lock/          the directory lock every decision is taken under (pid and start inside)
#
# THE VERBS.
#
#   gate_ask <kind> <key> [--within <seconds>] [--class <heavy class>]   rc 0, the request id on stdout: admitted.
#                  rc 75 at once, nothing filed: the asking agent's budget refuses the key (THE
#                  BUDGET; its line on stderr), or it carries an admission it cannot confirm while that
#                  request is admitted and not ended (THE ADMISSION CARRIED; its line on stderr, and
#                  gate_budget's for the same kind and key). rc 75: the time ran out; the request is kept with its turn, nothing ran, and
#                  its holder is cleared (holder=-), so it is nobody's and passed over until the
#                  next ask by the same who for the same key and kind (and landing) resumes it.
#                  rc 143: it was sent TERM while it waited; the request is handed back as a 75
#                  hands it back, and the asker then dies of the TERM (THE TERM TRAP). rc 2: a
#                  usage error or a store that cannot be written. It polls every
#                  ${BIONIC_GATE_POLL:-2} seconds and gives up before --within runs out;
#                  without --within it waits until admitted.
#   gate_end <id> <rc>       the run is over: writes ended= and rc=, and records its seconds and cores.
#                  rc 2 on a request never admitted: a caller that never asked cannot end it.
#   gate_end <id> <rc> --by <sid> [--why <reason>]
#                  (wave-36 T11; D8) stop-run's end, accepted whether or not the request was
#                  admitted: writes ended= rc= by= why= and records no seconds
#   gate_end <id> <rc> --by <sid> [--why <reason>] --waiting
#                  the same end, written only while the request was never admitted, read under the
#                  lock that admits; rc 3 and nothing written once it is admitted, so an end that
#                  withdraws an ask can never end a run
#   gate_state               share=<n> reserve=<n> used=<n> admitted=<n> waiting=<n> landing-waiting=<n> load=<1m>/<5m> promised=<cores>
#   gate_room [--owed <n>]   rc 0 while another writer may start, rc 1 otherwise, one line:
#                            room=<yes|no> load=<1m>/<5m> cores=<n> promised=<cores> waiting=<n>
#                            (waiting is printed, and decides nothing: wave-38 T5, D21)
#   gate_width_ask <landing> how many runners <landing> may start now, one whole number on stdout,
#                            rc 0 (rc 2 usage or store; rc 1 the lock). See THE WIDTH ASK.
#   gate_landing_open <landing> <carrier>
#                            the landing's carrier holds its place in line from now (THE LEASE),
#                            with the age of a held lease on file, else a fresh one; the age is
#                            printed, <first>:<seq>. rc 0; rc 2 usage or store; rc 1 the lock
#   gate_landing_close <landing> [<carrier>]
#                            the landing published, was returned or stalled: the lease is removed.
#                            rc 0 (nothing on file is rc 0 too); rc 1 when <carrier> does not hold it
#   gate_whole_open <tree>   rc 0 when an open whole request names <tree> (both read resolved):
#                            a whole run is running there, which its log, written once it ends, cannot say.
#                            It takes no lock.
#   gate_asked               names (a who each) on stdin; prints those with an OPEN request (see
#                            THE RULES, "open"), in the order given, and is rc 0 when it printed any.
#                            One read of the store answers every name, and it takes no lock.
#   gate_share               the machine's share, 1 to 100 (absent or unreadable: 92)
#   gate_reserve             the cores the person keeps from the share, 0 up to the machine's cores
#                            (absent or unreadable: 1)
#   gate_width               the workers the share has room for: floor(share × cores ÷ 100 − reserve), at least 1
#                            (6 at share 92 and reserve 1 on 8 cores); the budget and the runner's dry run read it
#   gate_list                one line per request: <id> <waiting|admitted|ended|killed|gone> …
#   gate_budget <kind> <key> rc 0 when the asking agent's budget admits the key (or there is no
#                            budget to hold it to); rc 75 and the budget's own line on stdout when
#                            it does not. gate_ask asks it first (THE BUDGET, below).
#
# WHICH VERBS WALK THE STORE. gate_ask, gate_end, gate_state, gate_room and gate_width_ask take the
# lock and run the scan (`_gate_scan`), which tallies the open requests and the held leases, prunes a
# spent lease (THE LEASE), writes the end of a killed
# one and prunes (below); so gate_state, gate_room and gate_width_ask, which read, also remove. gate_list takes the lock
# and only reads. gate_asked takes no lock and only reads. Neither of those two reaps or prunes.
#
# THE KNOBS. BIONIC_GATE_POLL (seconds between a waiter's polls, default 2) and BIONIC_GATE_KEEP
# (whole seconds a request that is no longer open is kept before the next scan removes it, default
# 86400; anything else is refused to the default, with one line on stderr per process). The
# duration records are never pruned. BIONIC_GATE_LOCK_TRIES (the lock's bound, in tries 0.02 s
# apart, default 500, about ten seconds; anything but a positive whole number is the default), so
# a suite can make the bound short enough to be missed in a row.
#
# WHAT IS PRUNED, AND WHAT "NEVER PRUNED" PROTECTED. A request nothing has ended used to be kept
# however old, so that a waiter's number and turn, and a run's record, could not be taken from
# under it. What that protected is a request somebody still holds. The live-holder rule protects
# exactly that and no more: an open request, whose holder lives, is never pruned, however old; a
# request that is not open is pruned once it is older than BIONIC_GATE_KEEP — an ended one by its
# ended=, one never admitted that nobody holds (holder=-, or its holder died) by its asked=, one
# killed unseen after the scan has written its end. Pruned in one batch, `xargs -0 rm -f`.
# A handed-back landing request is also ENDED by the scan once its row is finished or its holder has
# been gone past its window (wave-38 T31: A FINISHED ROW'S KEPT REQUESTS, above `_gate_head`), and is
# then kept BIONIC_GATE_KEEP from that end.
#
# WHO ASKS. `who` is `${CLAUDE_CODE_SESSION_ID:-none}:<agent>`, the agent BIONIC_GATE_AGENT, else
# the marker of the tree the ask is made in, else `main` (THE PLACE, below); the holder is `$$`,
# the process that runs the command and whose death ends its claim. The caller gives the command
# key: a suite's file name, otherwise the first 60 characters of the command.
#
# THE RULES, each taken under lock/:
#
#   alive     a request's holder is alive by lib/alive.sh's one rule, pid and start
#             (`alive_run`, called, not copied). Admitted, dead and never ended is killed:
#             the next locked act that reads it writes it ended=<now> rc=137, after which it
#             overlaps nothing.
#   open      (T71) ONE rule, `_gate_open`, which the scan, gate_list, gate_asked and the prune
#             all read: a request is open when it has no ended= line AND its holder is alive.
#             An open request is waiting (not admitted) or admitted; every other is ended,
#             killed, or gone (never admitted, nobody holds it). An open request counts in the
#             load and the promises and its who is showing; no other does, and none is kept
#             past BIONIC_GATE_KEEP unless its asked= (gone) or ended= (ended) is not a decimal
#             number: a file with no such number, an empty one among them, is never aged out.
#   order     among waiting requests whose holder is alive: kind=whole only when nothing
#             admitted is unfinished, then landing before work, then the lowest asked, ties by
#             id. Only the head of that order is admitted; nothing passes it.
#   memory    the live reading: _res_used_pct (while anything admitted is unfinished, the
#             larger of it and idle plus the admitted requests' memory promises, which this
#             gate makes 0) at most the share. Over the share it admits nothing.
#   processor _res_busy_cores plus the admitted processor promises the load does not carry yet
#             (`_gate_faded`) plus the newcomer's, at most share × cores ÷ 100 less the reserve
#             (`_gate_share_cores`), whether or not anything is admitted. An empty or unreadable
#             busy reading counts as 0 and every promise whole: the promises alone decide.
#   promise   a request promises 0 memory and the cores `_gate_cores_for` gives it: the key's
#             measured cores where a kept cost line carries them (`_gate_cost_cores`), but never more
#             than the room free at admission, max(1, floor(share cores - busy - faded)); else a prior.
#             A whole run, and a browser or compile run whose key has none, is promised that room;
#             every other request one suite's measured cost, resources.sh's `_res_suite_cores`. Live
#             load is the backstop: the readings above. The seconds are the key's recorded duration
#             (`_gate_seconds`), scaled by the load now over the load each run was admitted under,
#             0 with none. While the memory reading is unknown (-1) a
#             command is admitted only when nothing admitted is unfinished. A whole request admitted
#             is admitted alone.
#   duration  at gate_end: the seconds from admitted to ended and the cores the run used, one line
#             in the key's keyed file, <seconds>:<epoch>:<load>:<cores>: the request's load=, empty
#             when it has none, and the children's processor seconds from `times` in the holder's own
#             shell, less its cpu0= baseline, over the wall seconds, between 0.1 and the machine's cores.
#             A run of zero seconds has no measured time and writes none.
#   room      (wave-28 T13; D14, the owner's "Option 2") another writer may start only while
#             `_res_busy_cores` and `_res_busy_cores_5m`, each plus the processor promises of
#             admitted, unfinished requests the load does not carry yet (`_gate_faded`, the
#             processor rule's one sum) and <owed> times the suite cost (`_gate_cores_for
#             work`, what a writer not yet showing will be promised), are at most share × cores
#             ÷ 100 less the reserve; and `_res_used_pct` is at most the share. It reads admitted runs and the
#             owed count, never the queue (wave-38 T5; D21, ADR-060): a landing's runner waiting
#             at the gate used to answer room=no and close FILL for every writer.
#             <owed> is the caller's count of writers not yet showing: live writers that have
#             not asked the gate yet, plus the rows it has already offered on
#             this reading, so two asks on one reading give room once. A reading that cannot
#             be read (-1 or empty) gives no room unless nothing is admitted or owed.
#   width     (wave-38 T5; D21, D22) THE WIDTH ASK, above `gate_width_ask`: the admission rule
#             applied in sequence, answered to the oldest active landing and 0 to any other.
#   lease     (wave-38 T30; D22; A-T6-10) THE LEASE, above `gate_landing_open`: a landing whose
#             carrier holds a lease is active from its first ask until it publishes, is returned
#             or stalls, its run gaps included; a dead carrier's lease is pruned by the scan.
#   term      (wave-38 T5; AC-6.2) THE TERM TRAP, above `gate_ask`: a waiter sent TERM hands its
#             request back, so its number and asked= are the next ask's.
#   time      only `_res_now`, never SECONDS or date: a planted clock moves every wait.
#   belief    BIONIC_GATE_ADMIT=<id> is believed only while that request is admitted,
#             unfinished, and held by this process or one of its ancestors. With no such id,
#             an admitted, unfinished request whose live holder is this process or one of its
#             ancestors is the admission it runs under (the lineage, wave-32 T1): it is printed
#             and nothing is filed. An id that names such a request held by no ancestor is
#             refused, never asked past (THE ADMISSION CARRIED, above `_gate_admit`).
#             BIONIC_SLOT_HELD is not read at all.
#
#   budget    (wave-33 T3; D7, REQ-6 AC-6.2, AC-6.3) the ask is where a suite actually starts, so it
#             is where an agent's budget holds: see THE BUDGET, above `gate_budget`.
#
# No figure sized to a machine appears here: memory is a percentage, processor a share of the
# cores this process may use (`_res_cores`), and a command is promised what it measured, or a prior.
#
# BASH 3.2. No associative arrays, no `$BASHPID`, no `flock`.
#
# [WALL: tests/gate.test.sh]

# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

# The readers and the liveness rule come from their own libraries, soft-sourced as slots.sh
# sources resources.sh.
bionic_need resources.sh _res_used_pct
# Whether a holder is alive is lib/alive.sh's one rule (`alive_run`, over slots.sh's pid and start).
bionic_need alive.sh alive_run
# An instant has one reader, lib/time.sh's (wave-39 T17; D18): the finished-row read below dates the record by it.
# Its reader `_TIME_ISO_AWK` is set by time.sh alone, as `_time_epoch` is defined there alone, so one marks the other.
bionic_need time.sh _time_epoch
# THE LANDING KEY AND THE LANDING RECORD ARE lib/line.sh's (wave-39 T17; D18, AC-12.1): its alphabet (`landing_key`,
# `landing_key_ok`) and its record reader (`_LINE_FIELDS_AWK`, over `line_lines`, the record and the run's log read as one). Loaded when first needed, never at source: line.sh
# sources the worktree library, and most of the gate's callers ask about no landing. The reader is asked for by
# `line_value`, defined beside `_LINE_FIELDS_AWK` in lib/fields.sh, which line.sh sources: a key without its reader
# loads line.sh again.

_GATE_KEEP_DEFAULT=86400   # seconds a request that is no longer open is kept (BIONIC_GATE_KEEP's default)
_GD=""        # the store, set by each verb
_GATE_ME=""   # the real pid of the shell taking the lock, as lib/root.sh `bionic_id` reads it (a `$( )` subshell is not `$$`)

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

# _gate_cores — the cores this process may use, a whole number of at least 1 (`_res_cores`, else 1): the one count the reserve's
# bound and the share's room take.
_gate_cores() {
  local c
  c="$(_res_cores)"
  _res_is_uint "$c" && [ "$c" -ge 1 ] || c=1
  printf '%s\n' "$c"
}

# gate_reserve_ok <value> — rc 0 when <value> may be a reserve: a non-negative decimal of at most nine
# characters, no larger than the cores this process may use. THE ONE SITE of that rule: gate_reserve
# reads a refused file as 1, and the share verb refuses to write one, so the two cannot disagree.
gate_reserve_ok() {
  local c
  case "${1:-}" in ''|.*|*.|*[!0-9.]*|*.*.*|??????????*) return 1 ;; esac
  c="$(_gate_cores)"
  awk -v v="$1" -v c="$c" 'BEGIN { exit !(v + 0 <= c + 0) }'
}

# gate_reserve — the cores the person keeps for themselves, read beside the share: the first
# word of the first line of bionic/reserve, as `gate_reserve_ok` admits it. Anything else, the file
# absent among it, is 1: a machine that has a person at it never gives them every core.
gate_reserve() {
  local v=''
  { read -r v < "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/reserve"; } 2>/dev/null
  v="${v%%[[:space:]]*}"
  gate_reserve_ok "$v" || v=1
  awk -v v="$v" 'BEGIN { printf "%.10g\n", v + 0 }'
}

# _gate_share_cores — the processor room the share allows: share × cores ÷ 100 less the reserve,
# never under 1 and otherwise unfloored (6.36 at share 92 and reserve 1 on 8 cores), the cores
# being those this process may use (`_gate_cores`). THE ONE SITE of that product: gate_width
# floors it, and the admission test (`_gate_decide`) and the room (`_gate_room_line`) compare
# against it as it is, so they cannot drift apart and none keeps a formula of its own.
_gate_share_cores() {
  local c
  c="$(_gate_cores)"
  awk -v s="$(gate_share)" -v c="$c" -v r="$(gate_reserve)" \
    'BEGIN { x = s * c / 100 - r; if (x < 1) x = 1; printf "%.10g", x }'
}

# gate_width — the share's room as a whole number of workers: `_gate_share_cores` floored, at
# least 1. The budget and the runner's dry run read it; a whole run is promised the room free at
# its admission (`_gate_cores_for`) and sizes its workers from that promise.
gate_width() {
  awk -v l="$(_gate_share_cores)" 'BEGIN { w = int(l); if (w < 1) w = 1; print w }'
}

# ── the lock ─────────────────────────────────────────────────────────────────

_gate_lock() {  # rc 0 holding $_GD/lock; rc 1 when it cannot be had in its bound (about ten seconds)
  local lk="$_GD/lock" i=0 n="${BIONIC_GATE_LOCK_TRIES:-500}"
  case "$n" in ''|0|*[!0-9]*) n=500 ;; esac
  _GATE_ME=""; ! bionic_need root.sh bionic_id || ! bionic_id || _GATE_ME="${BIONIC_ID%%.*}"
  while ! _slots_claim "$lk" "$_GATE_ME"; do
    i=$((i + 1))
    [ "$i" -lt "$n" ] || return 1
    case "$(_slots_state "$lk")" in
      dead|orphan) _gate_steal "$lk" || sleep 0.02 ;;
      *) sleep 0.02 ;;
    esac
  done
}

# _gate_steal <lock> — drop a stale lock (a dead holder's, or one with no pid left by a claimer
# killed after its mkdir), one stealer at a time. The token sits BESIDE the lock (<lock>.steal, as
# lib/slots.sh's _slots_steal keeps its own): inside it, the token's mkdir would reset the lock's
# age and a lock with no pid would read `taking` to the stealer itself, so the gate never stole
# one (wave-36 T34). The lock is dropped only while it is still stale under the pid this stealer
# saw. A token older than the bound was left by a killed stealer; _slots_old clears it.
_gate_steal() {
  local p tok="$1.steal"
  p="$(_slots_pid_of "$1")"
  if ! mkdir "$tok" 2>/dev/null; then
    _slots_old "$tok" && rmdir "$tok" 2>/dev/null
    return 1
  fi
  if [ "$(_slots_pid_of "$1")" = "$p" ]; then
    case "$(_slots_state "$1")" in
      dead|orphan) _slots_drop "$_GD" "$1"; rmdir "$tok" 2>/dev/null; return 0 ;;
    esac
  fi
  rmdir "$tok" 2>/dev/null
  return 1
}

_gate_unlock() {
  [ "$(_slots_pid_of "$_GD/lock")" = "$_GATE_ME" ] && rm -rf "$_GD/lock"
}

# _gate_ancestor <pid>... — rc 0 when a <pid> is the process taking the lock or one of its
# ancestors; _G_ANC is the nearest one matched (the walk goes up from the process, once). A walk
# that matched none leaves where it stopped in _G_WALK, `<ps asks made>:<last answer>`, the answer
# empty when ps gave none, so a refusal can say which it was.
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

# ── a request ────────────────────────────────────────────────────────────────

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

# THE STORE IN ONE PASS. A walk of the store reads its requests in one awk, never each file's lines in the shell, a
# later line winning as in `_gate_read`. The paths go to its standard input, never its argument list, which a glob of
# thousands of requests overflows, and it opens each in turn, so a file pruned since the glob is skipped, not fatal.
# Each request is one row, its path and then its fields in `_gate_take`'s order, joined by \037; a file that cannot
# be read is a row of its path alone. No request named, no program.
_gate_pass() {  # <path>... -> _G_ROWS
  _G_ROWS=''
  [ -e "${1:-}" ] || return 0
  _G_ROWS="$(printf '%s\n' "$@" | awk -v F='key kind who tree asked holder admitted promise ended rc landing within record left load class cpu0' '
    BEGIN { n = split(F, k, " "); for (i = 1; i <= n; i++) at[k[i]] = i }
    { f = $0; split("", v); r = (getline l < f); if (r < 0) { print f; next }
      while (r > 0) { j = index(l, "="); if (j > 1 && (substr(l, 1, j - 1) in at)) v[at[substr(l, 1, j - 1)]] = substr(l, j + 1); r = (getline l < f) }
      close(f); o = f; for (i = 1; i <= n; i++) o = o "\037" v[i]; print o }' 2>/dev/null)"
}
_gate_take() {  # <row> -> rc 0, _G_FILE its path and the request's fields set as `_gate_read` sets them; rc 1 for no fields
  IFS=$'\037' read -r _G_FILE _R_key _R_kind _R_who _R_tree _R_asked _R_holder _R_admitted _R_promise _R_ended _R_rc \
    _R_landing _R_within _R_record _R_left _R_load _R_class _R_cpu0 <<< "$1"
  case "$1" in *$'\037'*) ;; *) return 1 ;; esac
}

_gate_alive() {  # the request last read has a live holder (holder=- is nobody)
  case "$_R_holder" in ''|-) return 1 ;; esac
  alive_run "${_R_holder%%:*}" "${_R_holder#*:}"
}

# _gate_num <string> — rc 0 and _G_NUM the string as a decimal whole number (leading zeros are
# zeros, never octal), when it is 1 to 15 digits; rc 1 for anything else. The prune's arithmetic
# passes through it: BIONIC_GATE_KEEP, a request's asked= or ended=, and the clock. The rest under
# the lock (the request numbers) does not.
_gate_num() {
  _G_NUM=''
  case "${1:-}" in ''|*[!0-9]*|????????????????*) return 1 ;; esac
  _G_NUM=$((10#$1))
}

# _gate_open — after _gate_read: THE RULE of which requests are open (see THE RULES). rc 0 when
# the request has no ended= line and its holder lives. Sets _R_state to what the request is:
#   waiting   open, not admitted            admitted  open, admitted
#   ended     ended                         killed    ended with rc over 128 (a signal; 137 is
#                                                     the gate's own write)
#   dying     admitted, never ended, holder dead: not yet written ended (the scan does)
#   gone      never admitted, nobody holds it (holder=-, or a dead holder)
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

# _gate_reap <file> — under the lock, after _gate_read: the request was admitted, has no ended
# line and its holder is dead, so it was killed. Written ended=<now> rc=137, it overlaps nothing
# admitted after now.
_gate_reap() {
  _R_ended="$(_res_now)" _R_rc=137
  printf 'ended=%s\nrc=137\n' "$_R_ended" >> "$1"
  _gate_reap_fact "${1##*/}"
}
# A KILLED RUN IS A RUN FACT: the shim that writes a run's line died with the run, so the gate that finds it
# killed writes it, `ev=run` with rc=137, to the run's log its request names (record=, a landing's run). A request
# that names no record is no run's the gate can name, and writes nothing there.
# Soft: a log that cannot be written changes no gate decision.
_gate_reap_fact() {  # <id> -> the reaped request's run line in its run's log
  case "$_R_record" in /*/*) ;; *) return 0 ;; esac
  bionic_need line.sh landing_key && bionic_need line.sh line_value || return 0
  line_run_event "$_R_record" rc=137 "key=$_R_key" "kind=$_R_kind" "tree=$_R_tree" \
    "landing=$_R_landing" "request=$1" >/dev/null 2>&1 || :
}

# _gate_holder <id> <holder> — under the lock: rewrites the request's holder line. Handed back
# (<holder> is -, a 75 or a TERM) it writes when, left=<now> (wave-38 T31; A-T31-4), which the scan
# reads as the instant its holder went; resumed, the left= line goes.
_gate_holder() {
  local f="$_GD/requests/$1"
  { grep -v -e '^holder=' -e '^left=' "$f"; printf 'holder=%s\n' "$2"
    [ "$2" != - ] || printf 'left=%s\n' "$(_res_now)"
  } > "$_GD/requests/.$1.tmp" && mv "$_GD/requests/.$1.tmp" "$f"
}

# _gate_common_dir <dir> — the repository's common git directory, from lib/root.sh's one resolver, which this
# library loads the first time it is asked; rc 1 and nothing for a <dir> that is no directory or sits in no
# repository, as a `cd` into it and a `git` there answered.
_gate_common_dir() {
  [ -d "${1:-}" ] || return 1
  bionic_need root.sh git_common_dir || return 1
  git_common_dir "$1"
}

# _gate_project [<dir>] — the project key of the checkout at <dir> (default: here), eight hex
# digits (wave-33 T1; D4, AC-8.6): the POSIX `cksum` of the repository's common git directory,
# resolved, so the main checkout and every worktree of one repository are one project and keep
# one history; a directory in no repository is a project of its own. A digest, not the path: a
# fixed width keeps `<project>%<key>` within a file name's length whatever the path, and cksum
# is on every POSIX system. Two projects whose digests collide share their durations, the cost
# of a 32-bit key: the landing's time limit for a same-named suite is all such a mix moves.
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

# _gate_class_heavy <class> — rc 0 when the class is one of the classifier's heavy classes. The names
# live in one table (lib/cmd-class.sh), loaded here only when a class is actually named, so an
# ask with no class pays nothing for it.
_gate_class_heavy() {
  [ -n "${1:-}" ] || return 1
  bionic_need cmd-class.sh cmd_class_heavy || return 1
  cmd_class_heavy "$1"
}

# _gate_cores_for <kind> [<class>] [<key> <project>] [<busy> <faded>] — the cores a request is promised.
# THE ONE SITE of the promise: the key's measured cores (`_gate_cost_cores`) where a kept line carries
# them, else a prior. A whole run, and a browser or compile run whose key has no measurement, sizes its
# own width, so it is promised the room free now, max(1, floor(`_gate_share_cores` - busy - faded)), and
# leaves the rest. A measured key is promised no more than that same room, printed as its line wrote it
# when under it: a measurement past the share would otherwise never fit and, at the head of the order,
# would hold every request behind it; the load reading then carries what the promise left out. A whole
# run's measurement is never read: it ran at the width it was given, so it measured its grant and not
# its need, and reading it would only ever narrow the next. Every other
# request is promised one suite's measured cost, resources.sh's `_res_suite_cores`, and so is the room's
# owed writer (`_gate_cores_for work`), so the promise and the room cannot disagree. <busy> and <faded>
# are the reading admission took; a caller that has none has them read here.
_gate_cores_for() {
  local c='' b f
  [ "${1:-work}" = whole ] || [ -z "${3:-}" ] || c="$(_gate_cost_cores "$3" "$4")"
  [ -n "$c" ] || [ "${1:-work}" = whole ] || _gate_class_heavy "${2:-}" || { _res_suite_cores; return; }
  if [ "$#" -ge 6 ]; then b="$5" f="$6"; else b="$(_res_busy_cores 2>/dev/null)"; f="$(_gate_faded "$(_res_now)" "$b")"; fi
  awk -v l="$(_gate_share_cores)" -v b="$b" -v f="$f" -v c="$c" \
    'BEGIN { x = int(l - b - f); if (x < 1) x = 1; if (c != "" && c + 0 <= x) print c; else print x }'
}

# THE ROBUST PICK, one text both readers of a cost file include, as `$_GATE_FITS_AWK` is shared:
# pick(a, n) sorts a[1..n] and returns, with three or more, the largest at or under twice their median,
# with fewer the largest, 0 with none. The seconds and the cores are picked by it alike.
_GATE_PICK_AWK='
function sortv(a, n,   i, j, x) { for (i = 2; i <= n; i++) { x = a[i]; for (j = i - 1; j >= 1 && a[j] > x; j--) a[j + 1] = a[j]; a[j + 1] = x } }
function median(a, n) { return (n % 2 ? a[(n + 1) / 2] : (a[n / 2] + a[n / 2 + 1]) / 2) }
function pick(a, n,   k, m) { if (n < 1) return 0; sortv(a, n); k = n; if (n >= 3) { m = median(a, n); while (k > 1 && a[k] > 2 * m) k-- }; return a[k] }
'

# _gate_cost_cores <key> <project> -> the cores the key's kept runs measured, the fourth field of its
# cost lines, picked by the robust pick and printed as the line wrote it; nothing when no kept line
# carries one. The keyed file only: an unkeyed 1.15.0 line holds its epoch in that place.
_gate_cost_cores() {
  awk -F: "$_GATE_PICK_AWK"'
    NF >= 4 && $4 ~ /^[0-9]+(\.[0-9]+)?$/ { n++; v[n] = $4 + 0; t[n] = $4 }
    END { if (n == 0) exit; p = pick(v, n); for (i = 1; i <= n; i++) if (t[i] + 0 == p) { print t[i]; exit } }' \
    "$(_gate_cost_file "$1" "$2")" 2>/dev/null
}

# _gate_seconds <key> <project> -> the key's promised duration in whole seconds, read from its kept
# lines: the keyed file's <seconds>:<epoch> lines, else, for a key with no keyed file, an unkeyed
# 1.15.0 file's third field; 0 with neither. The landing's time limit reads it.
# ROBUST TO ONE CONTENDED RUN (wave-38 T31; D21; A-orch-43; A-T31-1): with three or more kept, the
# largest at or below twice their median; with fewer, the largest. The largest alone let one run
# under three-builder contention (1775 s beside 760 and 669) promise past `ready --within 1700`, so
# no ready could start the suite; the median alone would promise less than a run still in range.
# THE PROMISE CARRIES ITS LOAD (wave-39 T8; D11, REQ-4 AC-4.1). A keyed line may carry a third field, the load
# its run was admitted under (`<seconds>:<epoch>:<load>`, gate_end). With three or more kept and EVERY one
# loaded, the promise is the median of the durations each scaled by <load now> over its own load (a load
# below one counts as one; the factor clamped to 0.5..4), bounded above by the largest kept, rounded up. A
# line with no load scales by 1: until three loaded lines are kept, or when the load now cannot be read
# (empty, `-`), the promise is the rule above, as before. The unkeyed 1.15.0 file is never loaded.
# <load now> defaults to `_res_busy_cores`, the gate's own 1-minute reading.
_gate_seconds() {  # <key> <project> [<load now>]
  local f keyed=1 now
  f="$(_gate_cost_file "$1" "$2")"
  [ -s "$f" ] || { f="$_GD/cost/${1//\//%}"; keyed=0; }
  [ -s "$f" ] || { echo 0; return 0; }
  if [ "$#" -ge 3 ]; then now="$3"; else now="$(_res_busy_cores 2>/dev/null)"; fi
  awk -F: -v keyed="$keyed" -v now="$now" "$_GATE_PICK_AWK"'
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
    }' "$f" 2>/dev/null
}

# _gate_promise <key> [<tree>] [<kind>] [<class>] [<busy> <faded>] -> <mem>:<cores>:<seconds>: 0
# memory, the cores `_gate_cores_for` promises (default work), and <key>'s recorded seconds in <tree>'s
# project (default: here), scaled by <busy> when it is given and by the gate's own reading when not.
_gate_promise() {
  local pk
  pk="$(_gate_project "${2:-}")"
  if [ "$#" -ge 6 ]; then
    printf '0:%s:%s\n' "$(_gate_cores_for "${3:-work}" "$4" "$1" "$pk" "$5" "$6")" "$(_gate_seconds "$1" "$pk" "$5")"
  else
    printf '0:%s:%s\n' "$(_gate_cores_for "${3:-work}" "${4:-}" "$1" "$pk")" "$(_gate_seconds "$1" "$pk")"
  fi
}

# _gate_scan — under the lock: tallies the open requests (`_gate_open`). Sets
#   _G_UNF      admitted and unfinished (holder alive, no ended)   _G_WHOLE  one of them is whole
#   _G_PROM     their "<mem>:<cores>:<seconds>:<admitted>" lines
#   _G_WAIT     waiting (holder alive, not admitted)   _G_LWAIT  of them, landings
#   _G_QUEUE    their "<kind> <asked> <id> <key>" lines
#   _G_LAND     the open (waiting or admitted) requests that name a landing: "L <landing> <asked> <id>"
#   _G_LEASE    the held leases (THE LEASE): "S <landing> <first> <seq>"; a spent lease is removed
# writes the end of every admitted request whose holder is dead (_gate_reap), ends a handed-back landing
# request whose row is finished or whose holder is gone past its window (`_gate_landing_end`), and removes, in one batch,
# every request that is not open and is older than BIONIC_GATE_KEEP seconds (ended: by its ended=;
# gone, never admitted and nobody's: by its asked=). A number it cannot read as decimal is never
# aged out; BIONIC_GATE_KEEP that is not a whole number of seconds is refused to 86400, with one
# stderr line a process.
_gate_scan() {
  local f id row keep="${BIONIC_GATE_KEEP:-$_GATE_KEEP_DEFAULT}" now='' born old=()
  if _gate_num "$keep"; then
    keep="$_G_NUM"
  else
    if [ -z "${_GATE_KEEP_SAID:-}" ]; then
      _GATE_KEEP_SAID=1
      echo "gate: BIONIC_GATE_KEEP='${keep:0:20}' is not a whole number of seconds; $_GATE_KEEP_DEFAULT is used" >&2
    fi
    keep="$_GATE_KEEP_DEFAULT"
  fi
  _G_UNF=0 _G_WHOLE=0 _G_PROM='' _G_WAIT=0 _G_LWAIT=0 _G_QUEUE='' _G_LAND='' _G_LEASE='' _G_DONE_FOR='' _G_DONE=''
  # THE LEASE (below): a held one is tallied, a spent one (its carrier dead) is removed here.
  if [ -d "$_GD/leases" ]; then
    for f in "$_GD"/leases/*.lease; do
      _gate_lease_read "$f" || continue
      _gate_lease_state
      case "$_L_state" in
        held) _G_LEASE="${_G_LEASE}S ${_L_landing} ${_L_first} ${_L_seq}
" ;;
        *) rm -f "$f" ;;
      esac
    done
  fi
  _gate_pass "$_GD"/requests/[0-9]*
  while IFS= read -r row <&3; do
    _gate_take "$row" || continue
    f="$_G_FILE"; id="${f##*/}"
    case "$id" in *[!0-9]*) continue ;; esac
    if ! _gate_open; then
      case "$_R_state" in
        dying) _gate_reap "$f"; continue ;;
        gone) born="$_R_asked"
              # A FINISHED ROW'S KEPT REQUEST (wave-38 T31; D22, AC-6.2; A-orch-43): ended here, then
              # kept BIONIC_GATE_KEEP from its end like any other.
              if [ "$_R_kind" = landing ] && _gate_landing_end "$f"; then born="$_R_ended"; fi ;;
        *) born="$_R_ended" ;;
      esac
      _gate_num "$born" || continue
      born="$_G_NUM"
      # `now` is read once, and only when a request that is not open is found.
      if [ -z "$now" ]; then
        if _gate_num "$(_res_now)"; then now="$_G_NUM"; else now=-; fi
      fi
      [ "$now" != - ] || continue
      [ "$((now - born))" -le "$keep" ] || old[${#old[@]}]="$f"
      continue
    fi
    [ -z "$_R_landing" ] || _G_LAND="${_G_LAND}L ${_R_landing} ${_R_asked} ${id}
"
    if [ -n "$_R_admitted" ]; then
      _G_UNF=$((_G_UNF + 1))
      [ "$_R_kind" != whole ] || _G_WHOLE=1
      _G_PROM="${_G_PROM}${_R_promise}:${_R_admitted}
"
    else
      _G_WAIT=$((_G_WAIT + 1))
      [ "$_R_kind" != landing ] || _G_LWAIT=$((_G_LWAIT + 1))
      _G_QUEUE="${_G_QUEUE}${_R_kind} ${_R_asked} ${id} ${_R_key}
"
    fi
  done 3<<< "$_G_ROWS"
  # One batch, however many: xargs cuts it to what an exec takes, and printf is a builtin.
  [ "${#old[@]}" -eq 0 ] || printf '%s\0' "${old[@]}" | xargs -0 rm -f
}

# ── A FINISHED ROW'S KEPT REQUESTS (wave-38 T31; D22, REQ-6 AC-6.2; A-orch-43) ──────────────────
#
# A landing's run that is handed back (holder=-, a 75 or a TERM) keeps its number for its row's next
# ask (AC-6.2), and nothing ended it once the row was done: 51 such requests, from rows already landed,
# sat in the store. The scan ends a landing request (kind=landing) that is not open when
#   row-finished  the landing record it named (record=) shows its row published, returned or stalled
#                 after its asked= (the record as line.sh's reader reads it, by name; the row is the landing
#                 key's last `:` field, spelt in the key's alphabet by line.sh `landing_key`), or
#   holder-gone   its holder has been gone longer than its window: since left= (the hand-back), or
#                 asked= for a holder that died uncleared; the window within= (A-T31-3), 1800 s when the
#                 request records none. A landing request that names no landing (asked before
#                 wave-38 T6 tagged them, as the 51 were) is ended by this rule alone (A-T31-8).
# It writes ended=<now> rc=gone by=gate why=<reason>. A live waiter is open, so never read here; one
# handed back within its window, its row not finished, is AC-6.2's killed waiter about to ask again,
# and is kept. A writer's work request is never read here (A-T31-2, A-T31-8).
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
  _R_ended="$now" _R_rc=gone
  printf 'ended=%s\nrc=gone\nby=gate\nwhy=%s\n' "$now" "$why" >> "$1"
}
# _gate_row_done <record> <row> <asked epoch> — rc 0 when <record> shows <row> published, returned or
# stalled after <asked>. The record's finishing events are read once a scan (_G_DONE_FOR, _G_DONE): line.sh's
# reader reads each line by name (`_LINE_FIELDS_AWK`, never `$2 == "ev=…"`), lib/time.sh dates its at= (an
# instant that is not one finishes nothing), and each row's latest finish is kept. Each row= is then written in
# the landing key's alphabet by line.sh `landing_key`, the function the key itself was written by, so a row
# keyed under one locale is matched under any other (wave-39 T17; D18, AC-12.1). No record reader of its own.
_gate_row_done() {
  local l ep
  if [ "$_G_DONE_FOR" != "$1" ]; then
    _G_DONE_FOR="$1"; _G_DONE=''
    bionic_need line.sh landing_key && bionic_need line.sh line_value && [ -n "${_TIME_ISO_AWK:-}" ] || return 1
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      ep="${l%%$'\t'*}"
      landing_key "${l#*$'\t'}" l
      _G_DONE="${_G_DONE}${l} ${ep}
"
    done <<EOF
$(line_lines "$1" | awk -F'|' "$_TIME_ISO_AWK$_LINE_FIELDS_AWK"'
      { ev = line_ev() }
      ev == "published" || ev == "returned" || ev == "stalled" {
        r = line_kv("row"); e = iso2epoch(line_kv("at"))
        if (r != "" && e >= 0 && (!(r in last) || e > last[r])) last[r] = e
      }
      END { for (r in last) printf "%d\t%s\n", last[r], r }' 2>/dev/null)
EOF
  fi
  [ -n "$_G_DONE" ] || return 1
  printf '%s\n' "$_G_DONE" | awk -v r="$2" -v a="$3" '$1 == r && $2 + 0 > a + 0 { f = 1 } END { exit !f }'
}

# _gate_head — the id the serve order admits next, from the last scan; nothing when none.
_gate_head() {
  printf '%s' "$_G_QUEUE" | awk -v unf="$_G_UNF" '
    NF >= 3 {
      if ($1 == "whole") { if (unf > 0) next; r = 0 }
      else r = ($1 == "landing" ? 1 : 2)
      print r, $2, $3
    }' | sort -n -k1,1 -k2,2 -k3,3 | awk 'NR == 1 { print $3 }'
}

_gate_reading() {  # the memory reading as a whole number, -1 when unknown
  local r
  r="$(_res_used_pct 2>/dev/null)"
  r="${r%%.*}"
  case "$r" in ''|*[!0-9]*) r=-1 ;; esac
  printf '%s' "$r"
}

_gate_idle() {  # <reading> — under the lock, after a scan: the idle file, kept current
  local v=''
  if [ "$_G_UNF" -eq 0 ] && [ "$1" -ge 0 ]; then
    printf '%s\n' "$1" > "$_GD/idle"
  fi
  { read -r v < "$_GD/idle"; } 2>/dev/null
  case "$v" in ''|*[!0-9.]*) v=0 ;; esac
  _G_IDLE="$v"
}

# THE READING WITHIN THE SHARE, one clause for its two readers (the collision note in the
# plan's ### T13): gate_room's memory test and the admission's (`_gate_decide`) both call it.
_GATE_FITS_AWK='function fits(r, share) { return r >= 0 && r <= share }'

# gate_usage <reading> — after a scan: memory in use as the gate counts it (D11), the one owner
# of that arithmetic (spec §3; read-structure-p6 #2). The reading itself while nothing admitted
# is unfinished; the larger of the reading and idle plus the admitted memory promises while
# something is; idle plus the promises when the reading is unknown; -1 when it is unknown and
# nothing is admitted.
gate_usage() {
  printf '%s' "$_G_PROM" | awk -F: -v r="${1:--1}" -v idle="${_G_IDLE:-0}" -v unf="${_G_UNF:-0}" '
    NF >= 3 { sm += $1 }
    END {
      u = r; if (unf > 0 || r < 0) { if (idle + sm > u) u = idle + sm }
      if (r < 0 && unf == 0) u = -1
      printf "%d", u
    }'
}

# _gate_faded <now> <busy> — after a scan: the admitted runs' processor promises as the load does not
# carry them yet. The 1-minute load average takes in a run over about its window, so each promise
# counts max(0, 1 - (now - admitted) / 60) of its cores: whole when admitted, nothing a minute on,
# when the load holds it. A running run is so counted once, never in the load and its promise both.
# While <busy> is not a number, or <now> or an admission time is unreadable, a promise counts whole:
# the promises alone decide. THE ONE SITE of that sum: admission, the room and the width ask read it.
# A caller that has not scanned has no list: an unset one is an empty one, so it reads a sum of 0.
_gate_faded() {
  printf '%s' "${_G_PROM:-}" | awk -F: -v now="$1" -v busy="$2" '
    function num(v) { return v ~ /^[0-9]+(\.[0-9]+)?$/ }
    NF >= 3 {
      w = 1
      if (num(busy) && num(now) && num($NF)) { w = 1 - (now - $NF) / 60; if (w > 1) w = 1; if (w < 0) w = 0 }
      s += $2 * w
    }
    END { printf "%.10g", s + 0 }'
}

# _gate_decide <id> — under the lock: rc 0 when this call admitted <id>.
_gate_decide() {
  local f="$_GD/requests/$1" reading p now busy fd
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  [ "$(_gate_head)" = "$1" ] || return 1
  [ "$_G_WHOLE" -eq 0 ] || return 1
  _gate_read "$f" || return 1
  # ONE READING OF THE LOAD (wave-39 T8; D11): the processor's busy cores decide the admission, scale the
  # promise's seconds, and are recorded as the run's load= for its cost line.
  # The promise is sized on that same reading and the same faded sum the test below reads.
  busy="$(_res_busy_cores 2>/dev/null)"
  now="$(_res_now)"
  fd="$(_gate_faded "$now" "$busy")"
  p="$(_gate_promise "$_R_key" "$_R_tree" "$_R_kind" "$_R_class" "$busy" "$fd")"
  if [ "$_G_UNF" -gt 0 ]; then
    [ "$reading" -ge 0 ] || return 1
  fi
  awk -v r="$reading" -v u="$(gate_usage "$reading")" -v share="$(gate_share)" -v lim="$(_gate_share_cores)" \
      -v busy="$busy" -v f="$fd" -v p="$p" "$_GATE_FITS_AWK"'
    BEGIN {
      split(p, n, ":")
      if (r >= 0 && !fits(u, share)) exit 1    # memory, the live reading: the hard limit
      if (busy + f + n[2] > lim) exit 1        # processor, the soft limit, with or without company
      exit 0
    }' || return 1
  printf 'admitted=%s\npromise=%s\n' "$now" "$p" >> "$f"
  case "$busy" in ''|.|*.*.*|*[!0-9.]*) : ;; *) printf 'load=%s\n' "$busy" >> "$f" ;; esac
  return 0
}

# _gate_enter <kind> <key> <who> [<landing>] [<within>] [<record>] [<class>] — under the lock: sets _GATE_ID to the request this
# ask holds. One by the same who for the same key AND kind, with no admitted line, whose holder was
# cleared (holder=-, a 75 or a TERM handed it back) and whose landing= is <landing> (none for none:
# wave-38 T5, so one row's ask never inherits another row's turn) is resumed, its holder
# rewritten; otherwise a new one takes the next number, so a live waiter's number is never taken
# over. A new request names <landing> on its landing= line when one is given.
#
# WHAT IT CANNOT RESUME IT ENDS (wave-36 T11; D8, AC-2.1). A never-admitted request by the same
# who for the same key whose holder is neither alive nor cleared was held by a process that died
# in its wait (a shim killed, a Bash call timed out): nothing will ask for it under its kind again,
# and resuming it under another kind ran a work ask as `kind=whole` (wave-35 request 2156). It is
# written `ended=<now> rc=gone`, whatever the kind asked now, and the ask takes a fresh number.
# A cleared request of another kind is left as it is: its who may still ask for it.
#
# THE LINEAGE (wave-32 T1; D5, design ledger Δ9). Before either, the same read of the store
# looks for the admission this process already runs under: an admitted, unfinished request
# whose holder is alive and is this process or one of its ancestors (_gate_ancestor's walk,
# the nearest holder winning). Then _GATE_ID is that request, _GATE_LINEAGE is 1, and nothing
# is filed or resumed: a nested runner that carries no id, or an id this store cannot believe
# (a scratch store's), is the holder's own work, and a request of its own could never be
# admitted while the ancestor's admission lives.
_gate_enter() {
  local id row max=0 holder tree now hps='' pairs='' i gone='' w=''
  holder="$$:$(_slots_since "$$")"
  _GATE_ID='' _GATE_LINEAGE=0
  _gate_pass "$_GD"/requests/[0-9]*
  while IFS= read -r row <&3; do
    [ -n "$row" ] || continue
    _gate_take "$row"; i=$?; id="${_G_FILE##*/}"
    case "$id" in *[!0-9]*) continue ;; esac
    [ "$id" -le "$max" ] || max="$id"
    [ "$i" = 0 ] || continue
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
    return 0
  fi
  _GATE_ID=$((max + 1))
  _gate_place; tree="$_GATE_TREE"
  [ -n "$tree" ] || tree="$(pwd -P)"
  now="$(_res_now)"
  # A LANDING'S RUN records its row's window and record (wave-38 T31; A-T31-3, A-T31-5): within= is the
  # span of the landing's lease when one is on file and not spent (the store's keep, written at its open),
  # else this ask's own --within; record= the landing record the runner named. The scan ends
  # the request by them once it is handed back and its row is finished or its holder gone past the window.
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
  } > "$_GD/requests/$_GATE_ID"
}

# _gate_believe <id> — under the lock: the admission passed down is this process's to use. rc 1
# with _G_LEG=ancestor when <id> is admitted, not ended and its holder alive, but that holder is
# not this process or an ancestor (_G_HP the holder); _G_LEG empty for every other refusal.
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

# ── THE ADMISSION CARRIED ────────────────────────────────────────────────────
#
# A worker of an admitted run carries the run's admission in BIONIC_GATE_ADMIT. While that request
# is admitted and not ended, a request of the worker's own could be admitted only once the run ends,
# and the run ends only once its worker does: it would wait on itself with no end. So a work or
# whole ask that carries an admission never gives up on the lock's bound. It keeps asking for the
# lock until it has it or its own time limit (--within) ends, with one line on stderr the first time
# the bound is missed. Then the admission is believed, or it is refused. If the request it names is
# admitted, not ended and its holder alive, but the ask cannot confirm it is that holder's (the
# lock not had in its time, or the holder neither this process nor an ancestor of it), it is
# refused at once, rc 75, with one line naming the admission and the leg that failed. Nothing is
# filed and nothing waits. The line is also kept for this shell's next gate_budget of the same kind
# and key, which is where tests/run.sh reads a refusal for the suite's verdict. An admission that
# names no live admitted request asks as an ask with none. So does a landing's ask, which tries the
# lock for one bound, as before.
_GATE_REFUSED_FOR="" _GATE_REFUSED_LINE="" _G_ADMIT_T0=""
_gate_admit() {  # <kind> <key> <within> -> rc 0 believed; 75 refused (_GATE_REFUSED_LINE); 1 asked as any other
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
    # The lock not had: the request is read without it, as gate_asked reads the store.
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

# ── THE PLACE: WHO ASKS, WHERE NO NAME IS CARRIED (wave-34 T2; D11, REQ-1 AC-1.2, AC-1.4) ─────────
#
# A shell does not know which agent it runs for, and rewriting its command to say so changes what
# the permission rules see (wave-33 T36). The place does know: a writer works in its own linked tree,
# and `spawn-worktree.sh create --for <name>` (or `mark`, on a re-dispatch) wrote the name, one line,
# to that tree's own git directory as `bionic-agent`. So the asker is BIONIC_GATE_AGENT when it is
# set, else the marker of the tree the ask is made in, else `main`. The main checkout's git directory
# is the common one, which no writer owns, so a marker there is never read.
#
# ONE PLACE AN ASK, AT MOST. The common directory (where the roster is) is lib/root.sh's `git_common_dir`;
# the tree's own git directory (the marker) and its top level (the request's tree=) come from one
# `git rev-parse`. All are asked when one of them is first needed and kept for the rest of the ask, so the
# call that always named the request's tree now names who asks as well.
_GATE_PLACED=0 _GATE_COMMON="" _GATE_GITDIR="" _GATE_TREE="" _GATE_AGENT=""
_gate_place() {  # once an ask: _GATE_COMMON, _GATE_GITDIR, _GATE_TREE, each empty where git cannot say
  local out
  [ "$_GATE_PLACED" != 1 ] || return 0
  _GATE_PLACED=1 _GATE_COMMON="" _GATE_GITDIR="" _GATE_TREE=""
  _GATE_COMMON="$(_gate_common_dir "$PWD")" || _GATE_COMMON=""
  out="$(git rev-parse --path-format=absolute --git-dir --show-toplevel 2>/dev/null)"
  { IFS= read -r _GATE_GITDIR; IFS= read -r _GATE_TREE; } <<< "$out"
  return 0
}
_gate_who() {  # sets _GATE_AGENT: the name carried, else the tree's marker, else main
  _GATE_AGENT="${BIONIC_GATE_AGENT:-}"
  [ -n "$_GATE_AGENT" ] || _gate_marker
  [ -n "$_GATE_AGENT" ] || _GATE_AGENT=main
  return 0
}
_gate_marker() {  # the marker's name into _GATE_AGENT, spelled as booked.sh spells --agent
  local m=""
  _gate_place
  [ -n "$_GATE_GITDIR" ] && [ "$_GATE_GITDIR" != "$_GATE_COMMON" ] && [ -f "$_GATE_GITDIR/bionic-agent" ] || return 0
  IFS= read -r m < "$_GATE_GITDIR/bionic-agent" || [ -n "$m" ] || return 0
  _GATE_AGENT="${m//[!A-Za-z0-9._+-]/_}"
}

# ── THE BUDGET, AT THE ASK (wave-33 T3; D7, REQ-6 AC-6.2, AC-6.3; ADR-052) ───────────────────
#
# WHY HERE. The Bash wall reads a command's text, and a script runs what its text cannot be made
# to say: a symlink to the runner, a variable holding its path, a capitalised spelling, a helper
# that calls it. wave-31 refused every script the wall could not read and so refused honest work
# (every in-tree script a writer edited) while passing what it could not see (a tracked symlink to
# the runner). Every suite a project's runner starts asks this gate first, so the ask is the one
# place that sees the run itself, however it was started; the budget is held here.
#
# WHO. The asking agent is the who's second half, `_gate_who`'s answer (THE PLACE, above): the name
# booked.sh exports for a suite the wall wraps, else the marker of the writer's tree the suite starts
# in. `main` is the main thread, which no budget holds.
#
# WHAT. The agent's roster row, `<project>/.bionic/tmp/roster-<session>.state`, the project being
# the asking checkout's repository (a worktree's is its main checkout's, where the roster lives),
# the row the last `roster-state/` line whose `name=` (as booked.sh spells it) or `agent_id=` is
# the agent. Its `suites_allowed=` and `re_executes=` are the budget, read as the wall reads them
# (first occurrence on the row, `none` the stated empty set, the run field percent-decoded). A
# row stating neither, or no row, holds nothing: the wall speaks for an agent no row places.
#
# THE RULE. A whole run (the key `tests/run.sh`) is admitted only when `run.sh` is in the set, as
# the wall's full-tree arm rules (a declared run never admits it). A suite key (`*.test.sh`) is
# admitted when it is in the set, or when a declared run names it as a word, or when `run.sh` is in
# the set and the key is not a suite run by a path: a budget that holds the whole run holds each of
# its suites. Each worker of a whole run asks for its own suite by name, and reaches this rule when it
# carries no admission, or one that names no live admitted request: one it cannot confirm is refused
# before this rule (THE ADMISSION CARRIED), and the lineage that would place it under the run is read
# after. Any other key (booked.sh's command key, a project's own runner) is not this rule's: the
# wall judged it. Compared folded where the filesystem folds (lib/cmd-class.sh `cmd_case_blind`, asked of the project).
#
# NOT JUDGED: a landing's ask (the landing proves what the plan says, not the writer's spend), and
# an admission believed from an ancestor (its own ask was judged; a nested run runs under it).
#
# REFUSED: exit 75 with one line, nothing filed and nothing run. RESIDUAL, NAMED: a suite started
# bare, by no runner, never asks, and a suite started outside the writer's own tree asks as main.
_GATE_BUDGET_LINE=""
_gate_budget_read() {  # <kind> <key> -> rc 0 admitted, 1 refused (_GATE_BUDGET_LINE set)
  local kind="$1" key="$2" agent sid="${CLAUDE_CODE_SESSION_ID:-}"
  local c root roster row seg allowed="" stated=no runs="" whole=no blind=0 verdict
  _GATE_BUDGET_LINE="" _GATE_PLACED=0
  _gate_who; agent="$_GATE_AGENT"
  [ "$kind" != landing ] || return 0
  case "$agent" in ''|main) return 0 ;; esac
  case "$sid" in ''|*[!A-Za-z0-9_-]*) return 0 ;; esac
  case "$key" in
    */*) case "$key" in *[!A-Za-z0-9._/-]*) return 0 ;; esac
         case "$key" in [Tt][Ee][Ss][Tt][Ss]/[Rr][Uu][Nn].[Ss][Hh]|*/[Tt][Ee][Ss][Tt][Ss]/[Rr][Uu][Nn].[Ss][Hh]) whole=yes ;; *) return 0 ;; esac ;;
    *[!A-Za-z0-9._+-]*) return 0 ;;
    *.[Tt][Ee][Ss][Tt].[Ss][Hh]|[Tt][Ee][Ss][Tt].[Ss][Hh]) : ;;
    *) return 0 ;;
  esac
  _gate_place; c="$_GATE_COMMON"
  [ -n "$c" ] || return 0
  case "$c" in
    */.git) root="${c%/.git}" ;;
    *) root="$_GATE_TREE"; [ -n "$root" ] || return 0 ;;
  esac
  # The roster library names the file; without it the roster reads as unreadable, and the call is admitted.
  bionic_need roster.sh roster_path && bionic_need fields.sh line_field_v || return 0
  roster="$(roster_path "$root" "$sid")"
  { [ -f "$roster" ] && [ ! -L "$roster" ] && [ -r "$roster" ]; } || return 0
  row="$(GATE_BUDGET_WHO="$agent" awk "$_LINE_FIELDS_AWK"'
    index($0, "roster-state/") == 1 {
      nm = line_kv_of($0, "name"); id = line_kv_of($0, "agent_id")
      sn = nm; gsub(/[^A-Za-z0-9._+-]/, "_", sn)
      w = ENVIRON["GATE_BUDGET_WHO"]
      if ((nm != "" && (nm == w || sn == w)) || (id != "" && id == w)) last = $0
    }
    END { printf "%s", last }' "$roster" 2>/dev/null)"
  [ -n "$row" ] || return 0
  local _seen=" " _k _segs
  IFS='|' read -r -a _segs <<< "$row"
  for seg in "${_segs[@]}"; do
    _k="${seg%%=*}"
    [ "$_k" != "$seg" ] || continue
    case "$_seen" in *" $_k "*) continue ;; esac
    _seen="$_seen$_k "
    case "$_k" in
      suites_allowed) allowed="${seg#suites_allowed=}"; [ -z "$allowed" ] || stated=yes ;;
      re_executes)    runs="${seg#re_executes=}"; runs="${runs//\%7C/|}"; runs="${runs//\%25/%}" ;;
    esac
  done
  [ "$stated" = yes ] || [ -n "$runs" ] || return 0
  [ "$allowed" != none ] || allowed=""
  if [ "${_GATE_CB_LOADED:-}" != yes ]; then
    _GATE_CB_LOADED=no
    bionic_need cmd-class.sh cmd_case_blind && _GATE_CB_LOADED=yes
  fi
  [ "$_GATE_CB_LOADED" != yes ] || ! cmd_case_blind "$root" || blind=1
  verdict="$(GATE_BUDGET_KEY="$key" GATE_BUDGET_SET="$allowed" GATE_BUDGET_RUNS="$runs" \
    awk -v whole="$whole" -v blind="$blind" 'BEGIN {
      k = ENVIRON["GATE_BUDGET_KEY"]; set = " " ENVIRON["GATE_BUDGET_SET"] " "; runs = ENVIRON["GATE_BUDGET_RUNS"]
      if (blind) { k = tolower(k); set = tolower(set); runs = tolower(runs) }
      if (whole == "yes") { print (index(set, " run.sh ") ? "ok" : "no"); exit }
      if (index(set, " " k " ")) { print "ok"; exit }
      if (index(set, " run.sh ") && k !~ /^(bash|sh|zsh|dash|ksh)_/) { print "ok"; exit }
      gsub(/[`"\047]/, " ", runs); n = split(runs, W, /[ \t]+/)
      for (i = 1; i <= n; i++) { w = W[i]; sub(/.*\//, "", w); W[i] = w; if (w == k) { print "ok"; exit } }
      # A SUITE RUN BY A PATH (wave-34 T7; D23, AC-14.5): the wall names a suite file that is not the
      # tree own tests/<name> by its run, `bash scripts/d/x.test.sh` as `bash_scripts_d_x.test.sh`, and the
      # budget records the suite by its file name. So a key that opens with a shell word and ends in
      # `_<entry>` is that entry run by a path; a bare key that only ends in it (user_x.test.sh) is not.
      if (k ~ /^(bash|sh|zsh|dash|ksh)_/) {
        m = split(set, E, / +/)
        for (i = 1; i <= m; i++) if (viaPath(k, E[i])) { print "ok"; exit }
        for (i = 1; i <= n; i++) if (viaPath(k, W[i])) { print "ok"; exit }
      }
      print "no"
    }
    function viaPath(k, e,   d) {
      if (tolower(e) !~ /\.test\.sh$/) return 0
      d = length(k) - length(e) - 1
      return d >= 2 && substr(k, d + 1) == "_" e
    }')"
  [ "$verdict" = no ] || return 0
  if [ "$whole" = yes ]; then
    _GATE_BUDGET_LINE="bionic: suite-run refused at the gate — a whole run is not on ${agent}'s budget; allowed: ${allowed:-(none)} (run your brief's suites; nothing ran)"
  else
    _GATE_BUDGET_LINE="bionic: suite-run refused at the gate — $key is not on ${agent}'s budget; allowed: ${allowed:-(none)}${runs:+ $runs} (run only the budgeted suites; nothing ran)"
  fi
  return 1
}

_gate_budget() {  # <kind> <key> — gate_ask's call: rc 0 admitted; 1 refused, its line on stderr
  _gate_budget_read "$1" "$2" && return 0
  printf '%s\n' "$_GATE_BUDGET_LINE" >&2
  return 1
}

gate_budget() {  # <kind> <key> -> rc 0 admitted; rc 75 refused, the budget's line on stdout
  # This shell's last ask refused for the admission it carried (THE ADMISSION CARRIED): that line.
  if [ -n "$_GATE_REFUSED_FOR" ] && [ "$_GATE_REFUSED_FOR" = "${1:-} ${2:-}" ]; then
    printf '%s\n' "$_GATE_REFUSED_LINE"; return 75
  fi
  _gate_budget_read "${1:-}" "${2:-}" && return 0
  printf '%s\n' "$_GATE_BUDGET_LINE"
  return 75
}

# ── THE ORDER: THE USER'S WORDS STOP EVERY SUITE ─────────────────────────────────────────────
#
# An order is what the user said, recorded by the poker's `order` verb as one event, and ended by
# `order lift` with another: an order event (act=given or lifted, said=<words>) appended to the bound
# run's log, which the reader answers with the order a version-14 plan's `order:` lines still give.
# With no run bound it is one line of record/orders.log under the docs root:
#
#   order: given <ISO-UTC> "<words>"
#   order: lifted <ISO-UTC> "<words>"
#
# The newest fact decides: a given order is an open order. tests/run.sh asks gate_order before it starts
# anything and, while an order is open, refuses with the user's words. Who runs it does not matter: the
# run read is the asking session's bound run, else the project's one open run, so a shell with no session
# key is refused by the same order; the log is read when no run holds an open one.
#
# gate_order_of <orders.log> -> the open order's `given <ISO-UTC> "<words>"`, rc 0; rc 1 when none.
# gate_order_plan <plan> -> the run's open order in the same shape, the reader's answer held with the run's
#   place (lib/proof.sh `proof_order_held`); rc 1 when none stands or it cannot be read.
# gate_order [<root>] -> the open order, as gate_order_of prints it, rc 0; rc 1 when none. The root
#   defaults to the project the working directory belongs to (lib/root.sh `project_root`, so a linked
#   tree reads its main checkout's run).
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

gate_order() {
  local root="${1:-}" run plan=""
  bionic_need root.sh project_root && bionic_need run.sh session_run && bionic_need run.sh docs_root || return 1
  [ -n "$root" ] || root="$(project_root "$PWD")"
  root="$(cd "$root" 2>/dev/null && pwd -P)" || return 1
  run="$(session_run "$root" "${CLAUDE_CODE_SESSION_ID:-}" 2>/dev/null)"
  case "$run" in
    'bound-open '*) plan="${run#bound-open }" ;;
    'fallback '*) plan="${run#fallback }" ;;
  esac
  [ -z "$plan" ] || ! gate_order_plan "$plan" || return 0
  gate_order_of "$(docs_root "$root")/record/orders.log"
}

# ── THE TERM TRAP (wave-38 T5; AC-6.2; ADR-060) ──────────────────────────────────────────────
#
# The drain stops a runner with TERM to it and to its descendants (line.sh `_line_kill_tree`). One
# still waiting here used to die with its holder naming a dead pid, so its who's next ask ended the
# request rc=gone and took a fresh number, the youngest in the queue. While gate_ask waits it traps
# TERM, and the trap only notes the signal (`_GATE_TERMED`). Between two of its own steps, never
# inside the lock, the wait then hands the request back as a 75 does (holder=-), ends rc=143 an
# admission granted on that same pass (nothing ran), puts back the TERM disposition its caller had
# and sends TERM to itself: the caller dies of it, or runs its own trap, as it did before. The row's
# next ask under the same who, key, kind and landing resumes the number and its asked=. SIGKILL
# runs no trap, so such a waiter's request is still ended rc=gone at its who's next ask. A TERM the
# caller ignores stays ignored, and no trap is set. Inside a subshell bash shows the parent's trap,
# which is not in force there, so it is put back as the default.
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
_gate_term_end() {  # <id> <admitted: 0|1> — TERM came while gate_ask waited: give back, then die of it
  if [ -n "$1" ]; then
    if [ "$2" = 1 ]; then gate_end "$1" 143 >/dev/null 2>&1 || :
    elif _gate_lock; then _gate_holder "$1" -; _gate_unlock
    fi
    echo "gate: request $1 handed back on TERM; it keeps its turn, ask again" >&2
  fi
  _gate_term_disarm
  bionic_need root.sh bionic_id && bionic_id && kill -TERM "${BIONIC_ID%%.*}" 2>/dev/null
}

# _gate_landing_ok <key> — rc 0 when <key> is a landing key: lib/line.sh `landing_key_ok`, the one alphabet
# (wave-39 T17; D18, AC-12.1). This spelt the alphabet itself as a bash pattern, whose ranges a UTF-8 locale widened.
_gate_landing_ok() {
  bionic_need line.sh landing_key && bionic_need line.sh line_value && landing_key_ok "${1:-}"
}

# ── the verbs ────────────────────────────────────────────────────────────────

gate_ask() {
  local kind="${1:-}" key="${2:-}" within='' poll="${BIONIC_GATE_POLL:-2}" start now
  local who='' id='' noted=0 rc land='' rec='' class=''
  _GATE_REFUSED_FOR="" _GATE_REFUSED_LINE="" _G_ADMIT_T0=""
  if [ "$#" -lt 2 ]; then
    echo "gate: usage: gate_ask <landing|work|whole> <key> [--within <seconds>] [--class <heavy class>]" >&2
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
  case "$kind" in landing|work|whole) ;; *) echo "gate: kind is landing, work or whole, not '$kind'" >&2; return 2 ;; esac
  case "$within" in *[!0-9]*) echo "gate: --within takes whole seconds, not '$within'" >&2; return 2 ;; esac
  [ -z "$class" ] || _gate_class_heavy "$class" || { echo "gate: --class is not a heavy class: '${class:0:20}'" >&2; return 2; }
  key="${key//$'\n'/ }"
  [ -n "$key" ] || { echo "gate: gate_ask needs a command key" >&2; return 2; }
  _gate_store || return 2

  # THE ADMISSION CARRIED (above `_gate_admit`): believed, refused, or asked for as any other.
  if [ -n "${BIONIC_GATE_ADMIT:-}" ]; then
    _gate_admit "$kind" "$key" "$within"; rc=$?
    if [ "$rc" -eq 0 ]; then printf '%s\n' "$BIONIC_GATE_ADMIT"; return 0; fi
    if [ "$rc" -eq 75 ]; then printf '%s\n' "$_GATE_REFUSED_LINE" >&2; return 75; fi
  fi
  # THE BUDGET (above): an off-budget suite or whole run is refused here, before a request is filed.
  _gate_budget "$kind" "$key" || return 75
  who="${CLAUDE_CODE_SESSION_ID:-none}:$_GATE_AGENT"
  # THE WIDTH ASK's landing (below): a landing's run names the landing it belongs to.
  if [ "$kind" = landing ] && [ -n "${BIONIC_GATE_LANDING:-}" ]; then
    if _gate_landing_ok "$BIONIC_GATE_LANDING"; then land="$BIONIC_GATE_LANDING"
    else echo "gate: BIONIC_GATE_LANDING='${BIONIC_GATE_LANDING:0:40}' is not a landing key; the request names none" >&2
    fi
  fi
  # ITS LANDING RECORD (wave-38 T31; A-T31-5): BIONIC_GATE_RECORD, one line, on a landing's run only.
  if [ -n "$land" ]; then
    case "${BIONIC_GATE_RECORD:-}" in *$'\n'*|*$'\r'*) ;; *) rec="${BIONIC_GATE_RECORD:-}" ;; esac
  fi

  # The time limit runs from the first missed bound when the admission carried was waited on.
  start="$_G_ADMIT_T0"; [ -n "$start" ] || start="$(_res_now)"
  _gate_term_arm
  while :; do
    if _gate_lock; then
      if [ -z "$id" ]; then
        _gate_enter "$kind" "$key" "$who" "$land" "$within" "$rec" "$class"
        if [ "$_GATE_LINEAGE" = 1 ]; then _gate_unlock; _gate_term_disarm; printf '%s\n' "$_GATE_ID"; return 0; fi
        id="$_GATE_ID"
      fi
      _gate_decide "$id"; rc=$?
      # THE BASELINE: what this shell has reaped so far, its own polls among it, is not the run's.
      if [ "$rc" -eq 0 ]; then _gate_cpu; printf 'cpu0=%s\n' "$_G_CPU" >> "$_GD/requests/$id"; fi
      _gate_unlock
      if [ "$rc" -eq 0 ]; then
        if [ "$_GATE_TERMED" = 1 ]; then _gate_term_end "$id" 1; return 143; fi
        _gate_term_disarm; printf '%s\n' "$id"; return 0
      fi
    fi
    if [ "$_GATE_TERMED" = 1 ]; then _gate_term_end "$id" 0; return 143; fi
    now="$(_res_now)"
    if [ -n "$within" ] && awk -v n="$now" -v p="$poll" -v d="$((start + within))" \
        'BEGIN { exit !(n + p > d) }'; then
      # Nobody polls it now: its holder is cleared, or a caller that lives on keeps the head.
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

# _gate_cpu — under the lock, in the calling shell and never inside `$( )`: _G_CPU, the children's user
# and system seconds that shell has reaped, the second line of `times`, to two decimals.
_gate_cpu() {
  times > "$_GD/lock/times" 2>/dev/null
  _G_CPU="$(awk 'NR == 2 { for (i = 1; i <= 2; i++) { x = $i; gsub(",", ".", x); split(x, a, "m"); sub(/s$/, "", a[2]); cpu += a[1] * 60 + a[2] } }
    END { printf "%.2f\n", cpu }' "$_GD/lock/times" 2>/dev/null)"
}

# gate_end runs in the holder's own shell, called directly and never inside `$( )`: the `times` it
# reads is that shell's reaped children, the run, and a subshell has reaped none of them.
gate_end() {
  local id="${1:-}" rc="${2:-}" f now secs reading cf ld cores i=0 by='' why='-' waiting=''
  case "$id" in ''|*[!0-9]*) echo "gate: usage: gate_end <id> <rc> [--by <sid> [--why <reason>]]" >&2; return 2 ;; esac
  case "$rc" in ''|*[!0-9]*) echo "gate: usage: gate_end <id> <rc> [--by <sid> [--why <reason>]]" >&2; return 2 ;; esac
  shift 2
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --by) by="${2:-}"; shift 2 2>/dev/null || shift ;;
      --why) why="${2:-}"; shift 2 2>/dev/null || shift ;;
      --waiting) waiting=1; shift ;;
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
    i=$((i + 1)); [ "$i" -lt 6 ] || { echo "gate: the lock could not be had; request $id not ended" >&2; return 1; }
  done
  _gate_read "$f"
  if [ -z "$_R_admitted" ] && [ -z "$by" ]; then
    _gate_unlock; echo "gate: request $id was never admitted" >&2; return 2
  fi
  if [ -n "$_R_ended" ]; then _gate_unlock; return 0; fi
  if [ -n "$waiting" ] && [ -n "$_R_admitted" ]; then _gate_unlock; return 3; fi
  now="$(_res_now)"
  if [ -n "$by" ]; then
    # STOPPED, NOT FINISHED (wave-36 T11; D8, AC-2.2): stop-run's end, admitted or not. It names who
    # stopped it and why, and a stopped run's seconds measure the stop, so none are recorded.
    printf 'ended=%s\nrc=%s\nby=%s\nwhy=%s\n' "$now" "$rc" "$by" "$why" >> "$f"
    secs=0
  else
    cf="$(_gate_cost_file "$_R_key" "$(_gate_project "$_R_tree")")"
    secs=$((now - _R_admitted)); [ "$secs" -ge 0 ] || secs=0
    printf 'ended=%s\nrc=%s\n' "$now" "$rc" >> "$f"
  fi
  # WHAT A RUN LEAVES: its seconds and its cores, one line in the key's keyed file, newest last, three
  # kept, the seconds for the landing's time limit and the cores for the key's next promise. A run of
  # zero seconds has no measured time and writes none. The load is the request's load=, the reading it
  # was admitted under, written empty when it has none so the cores keep their place. The cores are the
  # children's seconds (`_gate_cpu`) less the request's cpu0=, what the asking shell had reaped when
  # admitted (none when absent), over the wall seconds, capped at the machine's cores and floored at
  # 0.1, to two decimals.
  if [ "$secs" -gt 0 ]; then
    case "$_R_load" in ''|.|*.*.*|*[!0-9.]*) ld='' ;; *) ld="$_R_load" ;; esac
    _gate_cpu
    cores="$(awk -v u="$_G_CPU" -v u0="$_R_cpu0" -v s="$secs" -v c="$(_res_cores)" \
      'BEGIN { k = (u - u0) / s; if (c + 0 >= 1 && k > c + 0) k = c + 0; if (k < 0.1) k = 0.1; printf "%g\n", int(k * 100 + 0.5) / 100 }')"
    { cat "$cf" 2>/dev/null
      printf '%s:%s:%s:%s\n' "$secs" "$now" "$ld" "$cores"
    } | tail -n 3 > "$_GD/cost/.new.$id" && mv "$_GD/cost/.new.$id" "$cf"
  fi
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  _gate_unlock
  return 0
}

# gate_state — one line, the gate as it stands. It takes the lock and runs the scan, so it keeps
# the idle reading current, writes the end of a request found killed and prunes
# what the scan prunes; it starts and ends nothing.
gate_state() {
  local reading share used room load promised
  _gate_store || return 2
  _gate_lock || { echo "gate: the lock could not be had" >&2; return 1; }
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  _gate_unlock
  share="$(gate_share)"
  used="$(gate_usage "$reading")"
  # The loads and the promised cores, as gate_room reads them with nothing owed.
  room="$(_gate_room_line "$reading" 0)"
  load="${room#* load=}"; load="${load%% *}"
  promised="${room#* promised=}"; promised="${promised%% *}"
  printf 'share=%s reserve=%s used=%s admitted=%s waiting=%s landing-waiting=%s load=%s promised=%s\n' \
    "$share" "$(gate_reserve)" "$used" "$_G_UNF" "$_G_WAIT" "$_G_LWAIT" "$load" "$promised"
}

# _gate_room_line <reading> <owed> — after a scan: the room line, rc 0 when there is room.
# The loads print as read (-1 when empty); `promised` is the admitted runs' promises the load
# does not carry yet (`_gate_faded`) plus <owed> times the cores a writer not yet showing will be promised,
# `_gate_cores_for work` (wave-33 T1; Δ10; wave-38 T5: the suite cost, whatever is on record).
# `waiting` is printed and decides nothing (wave-38 T5; D21): the room is the admitted runs'.
_gate_room_line() {
  local b1 b5 most
  b1="$(_res_busy_cores 2>/dev/null)"; b5="$(_res_busy_cores_5m 2>/dev/null)"
  most="$(_gate_cores_for work)"
  awk -v r="$1" -v owed="$2" -v b1="${b1:--1}" -v b5="${b5:--1}" -v f="$(_gate_faded "$(_res_now)" "$b1")" \
      -v most="$most" -v share="$(gate_share)" -v lim="$(_gate_share_cores)" -v cores="$(_res_cores)" \
      -v unf="$_G_UNF" -v wait="$_G_WAIT" -v used="$(gate_usage "$1")" "$_GATE_FITS_AWK"'
    function known(v) { return v ~ /^[0-9]+(\.[0-9]+)?$/ }
    BEGIN {
      prom = f + owed * most
      quiet = (unf == 0 && owed == 0)
      room = 1
      if (!known(b1) || !known(b5) || r < 0) { if (!quiet) room = 0 }
      if (known(b1)) { if (b1 + prom > lim) room = 0 }
      if (known(b5)) { if (b5 + prom > lim) room = 0 }
      if (r >= 0 && !fits(used, share)) room = 0
      printf "room=%s load=%s/%s cores=%d promised=%g waiting=%d\n", (room ? "yes" : "no"), b1, b5, cores, prom, wait
      exit !room
    }'
}

# gate_room [--owed <n>] — may another writer start now? One line, and rc 0 for yes. It takes
# the lock for its scan, so it is a sampler too: like gate_state it keeps the idle reading current, writes the end of a request found killed and prunes what the scan
# prunes, and changes nothing else.
gate_room() {
  local owed=0 reading
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --owed) owed="${2:-}"; shift 2 2>/dev/null || shift ;;
      *) echo "gate: usage: gate_room [--owed <n>]" >&2; return 2 ;;
    esac
  done
  case "$owed" in ''|*[!0-9]*) echo "gate: --owed takes a whole number, not '$owed'" >&2; return 2 ;; esac
  _gate_store || return 2
  _gate_lock || { echo "gate: the lock could not be had" >&2; return 1; }
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  _gate_unlock
  _gate_room_line "$reading" "$((10#$owed))"
}

# ── THE LEASE (wave-38 T30; D22; A-T6-10, A-orch-29) ─────────────────────────────────────────
#
# WHY. D22 answers width to the oldest active landing "until it finishes". T5 read a landing as
# active only while one of its requests was open, so between one of its runs ending and its next ask
# (a pass restart, its red judge's run) a younger landing was answered at least 1, started a run, and
# the older then waited for it: landings interleaved at the gaps (A-T6-10). A lease is the landing's
# place in line, held by the process that carries it (line.sh `_line_carry`) from its first ask until
# it publishes, is returned or stalls, so a landing stays the oldest across its gaps.
#
#   held   its carrier lives (`alive_run`, the pid-and-start rule the requests' holders use): the
#          landing is active, ordered by its first-ask instant, ties by seq (THE WIDTH ASK).
#   spent  its carrier died (a killed ready), or it cannot be read:
#          the next scan removes it, so nothing waits forever.
#
# The lease is a second record beside the requests, never a replacement: a landing's runs still ask
# and are admitted as before, and a request handed back on TERM keeps its number (AC-6.2).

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

# _gate_lease_carrier <carrier> — rc 0 and _G_CARRIER `<pid>:<start>` for `<pid>` or `<pid>:<start>`,
# the start as `_slots_since` prints it (a date, spaces and colons in it), a bare pid taking its start
# now; rc 1 for anything else (no pid, or a line break).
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

# _gate_lease_put <landing> <carrier> <first> <seq> <span> — under the lock: the lease, by one rename.
_gate_lease_put() {
  local f
  f="$(_gate_lease_file "$1")"
  bionic_need root.sh bionic_new && bionic_new "$f.tmp" || return 1
  printf 'landing=%s\ncarrier=%s\nfirst=%s\nseq=%s\nspan=%s\n' "$1" "$2" "$3" "$4" "$5" >| "$BIONIC_NEW" && mv "$BIONIC_NEW" "$f" || { rm -f "$BIONIC_NEW"; return 1; }
}

# _gate_lease_args <verb> <landing> <carrier> — the shared checks: rc 0 with the store loaded,
# _G_CARRIER set (or empty when <carrier> is), and the lease directory made; rc 2 with a usage line.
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

# gate_landing_open <landing> <carrier> — the carrier holds <landing>'s place in line from now, and the
# lease's age, `<first>:<seq>`, is printed: a held lease of <landing> on file is taken over with its age,
# otherwise a fresh one is given. A fresh age is now and the next number of the store's counter
# (leases/seq), which never gives a number twice, so two leases opened at one instant are never tied.
# The span written is BIONIC_GATE_KEEP's default, the window a landing's run records (`_gate_enter`).
gate_landing_open() {
  local f now first='' seq='' n rc
  [ "$#" -eq 2 ] && [ -n "${2:-}" ] || { echo "gate: usage: gate_landing_open <landing key> <carrier pid[:start]>" >&2; return 2; }
  _gate_lease_args gate_landing_open "$1" "$2" || return 2
  _gate_lock || { echo "gate: the lock could not be had" >&2; return 1; }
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

# gate_landing_close <landing> [<carrier>] — the landing published, was returned or stalled: its lease
# is removed. With <carrier>, only while that carrier holds it (rc 1 otherwise, nothing changed), so a
# carrier that was taken over cannot close its successor's lease. Nothing on file is rc 0.
gate_landing_close() {
  local f rc=0
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] || { echo "gate: usage: gate_landing_close <landing key> [<carrier pid[:start]>]" >&2; return 2; }
  _gate_lease_args gate_landing_close "$1" "${2:-}" || return 2
  _gate_lock || { echo "gate: the lock could not be had" >&2; return 1; }
  f="$(_gate_lease_file "$1")"
  if _gate_lease_read "$f"; then
    if [ -z "$_G_CARRIER" ] || [ "$_L_carrier" = "$_G_CARRIER" ]; then rm -f "$f" || rc=2
    else rc=1
    fi
  fi
  _gate_unlock
  return "$rc"
}


# ── THE WIDTH ASK (wave-38 T5; D21, D22; AC-6.1; ADR-060) ────────────────────────────────────
#
# WHY. The drain used to size itself (`pressure_level(gate_width)`, 7 at share 92 on 8 cores) and
# file that many asks of a gate that admitted on spare capacity, about 3.5 of them: the rest
# queued, and while they queued the room said no to every writer. Now the drain asks the gate how
# many runners it may start, and starts that many; the gate answers with its own admission rule.
#
# gate_width_ask <landing> — one whole number on stdout, rc 0: how many runners <landing> may start
# now. <landing> is the key its runners' asks carry in BIONIC_GATE_LANDING (each such request's
# `landing=` line). Under the lock, after the scan:
#   order  a landing is ACTIVE while its carrier holds its lease (THE LEASE, below: from its first
#          ask until it publishes, is returned or stalls, the gaps between its runs included), and
#          a landing with no lease while an open request (waiting or admitted) names it. The oldest
#          is the one asked first: a leased landing by its first-ask instant, ties by the order the
#          leases were opened; one with no lease by its earliest open request, ties by id; at one
#          instant a lease goes first. A landing that is not the oldest active one, active itself
#          or not, is answered 0 until the older finishes (D22: landings one at a time at full
#          width; work fills what is left; wave-38 T30: "until it finishes" now spans its gaps).
#   count  the admission rule (`_gate_decide`'s) applied in sequence, no arithmetic of its own:
#          s starts at the admitted runs' promises the load does not carry yet (`_gate_faded`)
#          plus PROMISE for each waiting landing request (the order serves those before any new
#          landing ask); a run counts while _res_busy_cores + s + PROMISE is at most the share's
#          cores less the reserve, and each one counted adds PROMISE to s. PROMISE is `_gate_cores_for landing`, the suite cost, above 0, so the
#          room ends the count and no number caps it, whatever the machine. Nothing counts
#          while a whole run is admitted, or while the memory reading is over the share or unknown.
#   limit  the count is the whole answer, 0 included: the oldest landing waits like any request
#          while the load is over the line, and is served first when it falls (the order rule).
# The answer reads the store as it is: a runner started and not yet asking is not in it, so the
# caller asks again once the runners it started have asked.
# rc 2: not one argument, a key that is not a landing key (`_gate_landing_ok`), or a store that
# cannot be written; rc 1: the lock could not be had.
gate_width_ask() {
  local out
  if [ "$#" -ne 1 ] || ! _gate_landing_ok "${1:-}"; then
    echo "gate: usage: gate_width_ask <landing key>" >&2
    return 2
  fi
  out="$(_gate_width "$1")" || return $?
  printf '%s\n' "${out%% *}"
}

# _gate_width <landing> — THE WIDTH ASK's one reading: "<answer> <older landing, or ->", rc 0; rc 2 the
# store, rc 1 the lock.
_gate_width() {
  local land="$1" reading busy
  _gate_store || return 2
  _gate_lock || { echo "gate: the lock could not be had" >&2; return 1; }
  reading="$(_gate_reading)"
  _gate_scan
  _gate_idle "$reading"
  _gate_unlock
  busy="$(_res_busy_cores 2>/dev/null)"
  { printf '%s' "$_G_LAND"; printf '%s' "$_G_LEASE"; } | awk -v land="$land" \
      -v p="$(_gate_cores_for landing)" -v r="$reading" -v u="$(gate_usage "$reading")" \
      -v share="$(gate_share)" -v lim="$(_gate_share_cores)" -v busy="$busy" -v f="$(_gate_faded "$(_res_now)" "$busy")" \
      -v whole="$_G_WHOLE" -v lwait="$_G_LWAIT" "$_GATE_FITS_AWK"'
    function older(a, b) {
      if (T[a] != T[b]) return T[a] < T[b]
      if (C[a] != C[b]) return C[a] < C[b]
      return Q[a] < Q[b]
    }
    $1 == "S" { S[$2] = 1; SF[$2] = $3 + 0; SQ[$2] = $4 + 0; next }
    $1 == "L" {
      k = $2; a = $3 + 0; i = $4 + 0
      if (!(k in A) || a < A[k] || (a == A[k] && i < I[k])) { A[k] = a; I[k] = i }
      next
    }
    END {
      # The active landings and their age: a held lease by (first, 0, seq); one with no lease by
      # (its earliest open request, 1, its id).
      for (k in A) { act[k] = 1; T[k] = A[k]; C[k] = 1; Q[k] = I[k] }
      for (k in S) { act[k] = 1; T[k] = SF[k]; C[k] = 0; Q[k] = SQ[k] }
      me = (land in act)
      # The oldest of those older than <land> is the one named (any older one answers 0).
      ol = ""
      for (k in act) {
        if (k == land) continue
        if (!me || older(k, land)) { if (ol == "" || older(k, ol)) ol = k }
      }
      if (ol != "") { print 0, ol; exit }
      n = 0; p += 0
      if (!whole && r >= 0 && fits(u, share) && p > 0) {
        s = f + lwait * p
        while (busy + s + p <= lim) { n++; s += p }
      }
      print n, "-"
    }'
}

# gate_ask_into <idfile> <gate_ask args…> — gate_ask in THIS shell, its id read back through <idfile> into GATE_ASK_ID and the
# file removed; rc is gate_ask's. In `$( )` a subshell would be the holder and the `times` gate gate_end reads would miss what this
# shell reaped. GATE_ASK_FILE names the file while the ask waits, for a caller's exit trap.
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

# gate_ask_here <prefix> <gate_ask args…> — gate_ask_into over ${TMPDIR:-/tmp}/<prefix>.XXXXXX; with no file to be made, asked in `$( )`.
gate_ask_here() {
  local _gap="$1" _gaf
  shift
  if _gaf="$(mktemp "${TMPDIR:-/tmp}/$_gap.XXXXXX" 2>/dev/null)"; then gate_ask_into "$_gaf" "$@"; return; fi
  GATE_ASK_ID="$(gate_ask "$@")"
}

# gate_asked — names on stdin, one who per line: prints, in the order given, each that has an
# OPEN request (`_gate_open`: no ended= line and a live holder), and is rc 0 when it printed any.
# A writer with an open request is showing in the load or in a promise and is owed no longer; one
# whose request ended, or whose holder is gone, shows nowhere. It takes no lock and changes nothing.
#
# One pass reads the store (`_gate_pass`), so the cost does not grow with the writers asked about, and `_gate_open`
# is read on each request.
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

# gate_whole_open <tree> — rc 0 when an open (waiting or admitted) whole request names <tree>. The runner
# files its whole request before its first suite and ends it after its last, while the run's log and the
# record of it are written only once it has ended, so this request is the one fact that a whole run is
# running in a checkout. Both paths are compared resolved, so a symlinked spelling of the tree still matches.
gate_whole_open() {
  local want row got
  want="$(cd "${1:-}" 2>/dev/null && pwd -P)" || return 1
  _gate_pass "$(gate_dir)"/requests/[0-9]*
  while IFS= read -r row; do
    _gate_take "$row" && [ ! -L "$_G_FILE" ] && [ "$_R_kind" = whole ] && _gate_open || continue
    got="$(cd "$_R_tree" 2>/dev/null && pwd -P)" && [ "$got" = "$want" ] && return 0
  done <<< "$_G_ROWS"
  return 1
}

# gate_list — one line per request, lowest id first:
#   <id> <waiting|admitted|ended|killed|gone> kind=<k> asked=<e> admitted=<e|-> ended=<e|-> rc=<n|-> key=<key>
# killed: admitted and either ended with rc over 128 (the gate's _gate_reap writes 137; a run
# killed by a signal ends 128+n) or never ended with its holder dead. gone: never admitted, no
# live holder (a cleared one's number is kept for the next ask by the same who for the same key
# and kind, until BIONIC_GATE_KEEP; a dead holder's is ended, rc=gone, at that who's next ask
# for the key, and then lists ended).
# The state is `_gate_open`'s; gate_list takes the lock and reads, and prunes and reaps nothing.
gate_list() {
  local row id st
  _gate_store || return 2
  _gate_lock || { echo "gate: the lock could not be had" >&2; return 1; }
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
