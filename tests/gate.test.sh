#!/bin/bash
# tests/gate.test.sh — payload/scripts/lib/gate.sh: one gate admits every heavy command on the machine's present reading,
# one core a command, keeping only durations.
# Hermetic: the model world (tests/lib/world.sh) holds a planted machine and clock, a gate store and a CLAUDE_CONFIG_DIR.
# Askers are real processes, since a holder's liveness is the gate's own pid-and-start rule; the share file and the store are
# real files. Every "waits" row stands beside a positive on the same request; each mutation arm runs on a copy of
# payload/scripts/lib, anchored first and proved to run before its claim is read.
# Usage: bash tests/gate.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/wait.sh"
. "$(dirname "$0")/lib/newest-bash.sh"
. "$(dirname "$0")/lib/landed-cost.sh"
. "$(dirname "$0")/lib/own-pid.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
GATE="$REPO_ROOT/payload/scripts/lib/gate.sh"

unset BIONIC_SLOT_HELD BIONIC_SLOT_PLACE BIONIC_GATE_ADMIT BIONIC_GATE_AGENT BIONIC_NOW_EPOCH \
  BIONIC_GATE_POLL BIONIC_PROBE_PROC GIT_DIR GIT_WORK_TREE

BG=""
kill_tree() {
  local c
  for c in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$c"; done
  kill -KILL "$1" 2>/dev/null
}
trap reap EXIT
. "$(dirname "$0")/lib/world.sh"

export CLAUDE_CONFIG_DIR="$WORLD_ROOT/home"
export CLAUDE_CODE_SESSION_ID="$WORLD_SID"
export BIONIC_GATE_POLL=0.05
export GATE_LIB="$GATE"

PROMISE="$( . "$REPO_ROOT/payload/scripts/lib/resources.sh" 2>/dev/null; _res_suite_cores 2>/dev/null )"
pr() { awk -v p="${PROMISE:-0}" -v n="$1" 'BEGIN { printf "%g", p * n }'; }
mkdir -p "$CLAUDE_CONFIG_DIR/bionic"
printf '0\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"

if [ -r "$GATE" ] && bash -n "$GATE" 2>/dev/null; then
  ok "subject present and parses: payload/scripts/lib/gate.sh"
else
  no "subject present and parses: payload/scripts/lib/gate.sh" "missing or unparseable"
fi
expect_regex "PR.0 resources.sh's reader names one suite's cost in cores, a positive decimal" \
  '^[0-9]+(\.[0-9]+)?$' "$PROMISE"


# busy.sh: BUSY_FILE=<f> is the cores in use, so they can fall under a waiter; `-` in it is a figure nobody can read.
cat > "$WORLD_ROOT/busy.sh" <<'BUSY'
_res_busy() { local b n; b="$(cat "$BUSY_FILE")"; case "$b" in ''|*[!0-9.]*) return 1 ;; esac; n="$(_res_now)"; echo "$b $((n - 2)) $n"; }
BUSY

# asker.sh <dir> <name> <kind> <key> <within> — one asking process; its id and rc land in <dir>/<name>.id and <name>.rc.
# Env: HOLD=1 hold once admitted until <name>.go; CHILD=<n> run asker <n> as a child with BIONIC_GATE_ADMIT=<id>
# (CHILD_ADMIT, CHILD_KIND, CHILD_KEY, CHILD_WITHIN, CHILD_WAIT, CHILD_PS override its ask); RUNNER=1 ask as tests/run.sh;
# ENDFIRST, WORK, PLANT_CPU, CLASS, AGENT (two askers sharing a who), LIVE and COUNT as their names say.
cat > "$WORLD_ROOT/asker.sh" <<'ASKER'
d="$1"; n="$2"; kind="$3"; key="$4"; within="$5"
printf '%s\n' "$$" > "$d/$n.pid"
export BIONIC_GATE_AGENT="${AGENT:-$n}"
. "$GATE_LIB" 2>/dev/null
[ -z "${BUSY_FILE:-}" ] || . "$WORLD_ROOT/busy.sh"
case "${PLANT_CPU:-}" in *:*) times() { printf '0m0.00s 0m0.00s\n0m%ss 0m0.00s\n' "${PLANT_CPU%%:*}"; } ;; esac
if [ "${COUNT:-0}" = 1 ]; then   # <name>.count: lock, scan, look
  eval "_c_lock() $(declare -f _gate_lock | sed 1d)"; eval "_c_scan() $(declare -f _gate_scan | sed 1d)"
  _gate_lock() { echo lock >> "$d/$n.count"; _c_lock; }
  _gate_scan() { echo scan >> "$d/$n.count"; _c_scan; }
  sleep() { [ "$1" != "$BIONIC_GATE_POLL" ] || echo look >> "$d/$n.count"; command sleep "$@"; }
fi
if [ "${OLD:-0}" = 1 ]; then   # an asker of a build without the pass: it writes the head it finds, and counts nothing
  eval "_o_decide() $(declare -f _gate_decide | sed 1d)"
  _gate_decide() { _o_decide "$1"; set -- $?; [ -z "${_G_LOOK:-}" ] || printf '%s\n' "$_G_LOOK" > "$_GD/head"; _G_LOOK=''; return "$1"; }
fi
[ "${ORDER:-}" != work-first ] || _gate_head() {   # the order of a build that served work ahead of follow
  printf '%s' "$_G_QUEUE" | awk -v unf="$_G_UNF" 'NF >= 3 { if ($1 == "whole") { if (unf > 0) next; r = 0 }
    else r = ($1 == "landing" ? 1 : ($1 == "work" ? 2 : 3)); print r, $2, $3 }' | sort -n -k1,1 -k2,2 -k3,3 | awk 'NR == 1 { print $3 }'
}
if [ "${RUNNER:-0}" = 1 ]; then
  gate_ask_here gate-id "$kind" "$key" --within "$within" 2>"$d/$n.err"; rc=$?; id="$GATE_ASK_ID"
  [ "$rc" != 75 ] || gate_refusal "$kind" "$key" > "$d/$n.refusal"
else
  id="$(gate_ask "$kind" "$key" --within "$within" ${CLASS:+--class "$CLASS"} 2>"$d/$n.err")"; rc=$?
fi
printf '%s\n' "$id" > "$d/$n.id"
printf '%s\n' "$rc" > "$d/$n.rc.tmp" && mv "$d/$n.rc.tmp" "$d/$n.rc"
if [ "$rc" != 0 ]; then
  [ "${LIVE:-0}" = 1 ] || exit 0
  i=0
  while [ ! -f "$d/$n.go" ] && [ "$i" -lt 1200 ]; do i=$((i + 1)); sleep 0.05; done
  exit 0
fi
[ "${ENDFIRST:-0}" != 1 ] || gate_end "$id" 0
if [ -n "${CHILD:-}" ]; then
  ( kid="$CHILD"; adm="${CHILD_ADMIT-$id}"; ck="${CHILD_KIND:-$kind}"; cy="${CHILD_KEY:-$key}"
    cw="${CHILD_WITHIN:-0}"
    i=0; while [ -n "${CHILD_WAIT:-}" ] && [ ! -f "$CHILD_WAIT" ] && [ "$i" -lt 1200 ]; do i=$((i + 1)); sleep 0.05; done
    [ -z "${CHILD_PS:-}" ] || export PATH="$CHILD_PS:$PATH"
    unset CHILD CHILD_ADMIT CHILD_KIND CHILD_KEY CHILD_WITHIN CHILD_WAIT CHILD_PS ENDFIRST HOLD WORK
    if [ "$adm" = - ]; then unset BIONIC_GATE_ADMIT; else export BIONIC_GATE_ADMIT="$adm"; fi
    bash "$0" "$d" "$kid" "$ck" "$cy" "$cw" )
fi
[ -z "${WORK:-}" ] || bash -c "$WORK"
[ -z "${PLANT_CPU:-}" ] || times() { printf '0m0.00s 0m0.00s\n0m%ss 0m0.00s\n' "${PLANT_CPU#*:}"; }
[ "${HOLD:-0}" = 1 ] || exit 0
i=0
while [ ! -f "$d/$n.go" ] && [ "$i" -lt 1200 ]; do i=$((i + 1)); sleep 0.05; done
gate_end "$id" 0; printf '%s\n' "$?" > "$d/$n.endrc"
ASKER

fresh() {  # <name> — a row of its own: asker directory, gate store, share 80, clock 1000
  reap
  D="$WORLD_ROOT/rows/$1"
  mkdir -p "$D"
  export BIONIC_GATE_DIR="$D/gate"
  printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
  world_clock 1000
}
ask_bg() {  # <name> <kind> <key> <within> — an asker in the background (HOLD/CHILD/WORK pass)
  bash "$WORLD_ROOT/asker.sh" "$D" "$@" >/dev/null 2>&1 &
  BG="$BG $(own_pid $!)"
}
reap() {  # the last row's askers that still poll or hold: killed, so no row feeds the next
  local p
  for p in $BG; do [ "$(own_pid "${p%%:*}")" = "$p" ] && { kill_tree "${p%%:*}"; wait "${p%%:*}" 2>/dev/null; }; done
  BG=""
}
ask_fg() {  # <name> <kind> <key> <within> — an asker in the foreground; prints its rc
  bash "$WORLD_ROOT/asker.sh" "$D" "$@"
  cat "$D/$1.rc" 2>/dev/null || echo none
}
has() { [ -e "$D/$1" ]; }
rc_of() { cat "$D/$1.rc" 2>/dev/null || echo none; }
id_of() { cat "$D/$1.id" 2>/dev/null; }
nreq() {
  ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | grep -c '^[0-9][0-9]*$'
}
nreq_is() { [ "$(nreq)" = "$1" ]; }
field() {
  [ -n "${1:-}" ] || return 0
  sed -n "s/^$2=//p" "$BIONIC_GATE_DIR/requests/$1" 2>/dev/null | tail -n 1
}
req_of() {
  grep -l "^who=$WORLD_SID:$1\$" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | head -n 1 | sed 's#.*/##'
}
asked_by() { [ -n "$(req_of "$1")" ]; }
lk() { field "$(req_of "$1")" looked; }
# looked <name>... — each asker ended, or decided at the planted clock.
looked() { local n; for n in "$@"; do has "$n.rc" || [ "$(lk "$n")" = "$(cat "$BIONIC_NOW_FILE")" ] || return 1; done; }
release() {
  touch "$D/$1.go"
  wait_for 20 has "$1.endrc"
}
busy() { printf '%s\n' "$1" > "$D/busy.tmp" && mv "$D/busy.tmp" "$D/busy"; }
tu_looks() { local c; c="$(grep -c '^look$' "$D/$1.count" 2>/dev/null)"; [ "${c:-0}" -ge "$2" ]; }
dead() { ! kill -0 "$1" 2>/dev/null; }
resumed() {
  case "$(field "$1" holder)" in "$(cat "$D/$2.pid" 2>/dev/null):"*) return 0 ;; esac
  return 1
}
state() {
  ( . "$GATE_LIB" 2>/dev/null; gate_state 2>&1 )
}
st_f() { state | tr ' ' '\n' | sed -n "s/^$1=//p"; }   # <field> -> its value in the state line
room() { ( . "$GATE_LIB" 2>/dev/null; [ -z "${BUSY_FILE:-}" ] || . "$WORLD_ROOT/busy.sh"; gate_room "$@" 2>&1 ) | sed -n 's/^room=\([a-z]*\) .* promised=\([^ ]*\) .*/promised=\2 room=\1/p'; }
want() { ( . "$GATE_LIB" 2>/dev/null; _gate_store && _gate_want "$@" ); }   # -> <cores>:<seconds>:<recorded seconds>
glist() { ( . "$GATE_LIB" 2>/dev/null; gate_list 2>&1 ); }
pk_here() {
  ( . "$GATE_LIB" 2>/dev/null; _gate_project "${1:-$(pwd -P)}" 2>/dev/null )
}
costf() {
  printf '%s/cost/%s%%%s\n' "$BIONIC_GATE_DIR" "$(pk_here "${2:-}")" "$(printf '%s' "$1" | tr / %)"
}

MUT="$WORLD_ROOT/mutants"
mutant() {
  mkdir -p "$MUT/$1"
  cp -R "$REPO_ROOT/payload/scripts/lib" "$MUT/$1/lib"
  printf '%s\n' "$MUT/$1/lib/gate.sh"
}

section "§SHARE — one share per machine (AC-2.1)"
fresh share
world_machine 8 8192 55 1.0
rm -f "$CLAUDE_CONFIG_DIR/bionic/share"
expect_eq "S.1 no share file: gate_share prints 92, the default" "92" "$( . "$GATE_LIB" 2>/dev/null; gate_share )"
for bad in abc 0 101 "" 1234; do
  printf '%s\n' "$bad" > "$CLAUDE_CONFIG_DIR/bionic/share"
  expect_eq "S.2 an unreadable share '$bad' is 92, the default" "92" "$( . "$GATE_LIB" 2>/dev/null; gate_share )"
done
printf '70\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
expect_eq "S.2b a share file holding 70 is 70, not the default" "70" "$( . "$GATE_LIB" 2>/dev/null; gate_share )"
printf '50\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
for p in A B; do
  mkdir -p "$D/proj$p/.bionic/docs/plans"
  printf 'share: 90\ngate-share: 90\n' > "$D/proj$p/.bionic/config.yaml"
  printf -- '---\nshare: 90\n---\nshare=90\n' > "$D/proj$p/.bionic/docs/plans/p.plan.md"
done
world_cost k 30
shA="$(cd "$D/projA" && . "$GATE_LIB" 2>/dev/null; gate_share)"
shB="$(cd "$D/projB" && . "$GATE_LIB" 2>/dev/null; gate_share)"
expect_eq "S.3 project A, its config and plan saying 90, reads the machine's share 50" "50" "$shA"
expect_eq "S.4 project B reads the same share" "50" "$shB"
rA="$(cd "$D/projA" && ask_fg a work k 0)"
rB="$(cd "$D/projB" && ask_fg b work k 0)"
expect_eq "S.5 at share 50, a reading of 55 is refused in project A (rc 75)" "75" "$rA"
expect_eq "S.6 and in project B (rc 75)" "75" "$rB"
expect_eq "S.7 project A's request names its tree" "$(cd "$D/projA" && pwd -P)" "$(field "$(req_of a)" tree)"
expect_eq "S.8 project B's request names its own" "$(cd "$D/projB" && pwd -P)" "$(field "$(req_of b)" tree)"
printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
expect_eq "S.9 the same ask at share 80 is admitted (55 + 10 ≤ 80)" "0" "$(cd "$D/projA" && ask_fg a2 work k 0)"
expect_eq "S.10 the store defaults to \$CLAUDE_CONFIG_DIR/bionic/gate" "$CLAUDE_CONFIG_DIR/bionic/gate" \
  "$( unset BIONIC_GATE_DIR; . "$GATE_LIB" 2>/dev/null; gate_dir )"

shr() {  # <share> <reserve|-> — the room over planted files; - leaves no reserve file
  printf '%s\n' "$1" > "$CLAUDE_CONFIG_DIR/bionic/share"; rm -f "$CLAUDE_CONFIG_DIR/bionic/reserve"
  [ "$2" = - ] || printf '%s\n' "$2" > "$CLAUDE_CONFIG_DIR/bionic/reserve"
  ( . "$GATE_LIB" 2>/dev/null; _gate_share_cores )
}
expect_eq "S.19 share 92, reserve 1, 8 cores: 6.36 (7.36 less the person's core)" "6.36" "$(shr 92 1)"
expect_eq "S.20 no reserve file reads the same: the default is 1" "6.36" "$(shr 92 -)"
expect_regex "S.21 gate_state carries reserve=1 after share=" '^share=92 reserve=1 ' "$(shr 92 1 >/dev/null; . "$GATE_LIB" 2>/dev/null; gate_state)"
expect_eq "S.22 reserve 0 leaves the whole share: 7.36" "7.36" "$(shr 92 0)"

share_verb() {  # <args...> -> the verb's output; BIONIC_CLAUDE_HOME stays as the caller set it
  ( cd "$D" && env HOME="$WORLD_ROOT/nohome" BIONIC_PLUGINS_DIR="$WORLD_ROOT/no-plugins" \
      bash "$REPO_ROOT/hooks/session-poker.sh" share "$@" 2>&1 )
}
fresh sharev
world_machine 8 8192 55 1.0
world_cost k 30
expect_eq "S.11 the verb prints the share the gate reads (80 from fresh), with the reserve, cores and room" "share=80 reserve=0 cores=8 room=6.4" "$(share_verb)"
expect_eq "S.12 share 50 exits 0 and the gate's share is 50" "0|50" \
  "$(share_verb 50 >/dev/null; echo "$?")|$( . "$GATE_LIB" 2>/dev/null; gate_share )"
expect_eq "S.13 at the set share 50, a reading of 55 is refused (rc 75)" "75" "$(ask_fg v1 work k 0)"
share_verb 80 >/dev/null
expect_eq "S.14 the verb sets it back to 80 and the same ask is admitted (rc 0)" "0" "$(ask_fg v2 work k 0)"
share_verb 101 >/dev/null; S15_RC=$?
expect_eq "S.15 a refused value exits 1 and leaves the file as it was (80)" "1|80" "$S15_RC|$(sed -n 1p "$CLAUDE_CONFIG_DIR/bionic/share")"
expect_eq "S.16 and the verb's print is the gate's (share=80)" "share=$( . "$GATE_LIB" 2>/dev/null; gate_share )" "$(share_verb | cut -d' ' -f1)"
BCH="$D/bch"; mkdir -p "$BCH/bionic"; printf '33\n' > "$BCH/bionic/share"
BIONIC_CLAUDE_HOME="$BCH" share_verb 45 >/dev/null
expect_eq "S.17 with BIONIC_CLAUDE_HOME set the verb's write and gate_share's read meet (45)" "45" \
  "$(env BIONIC_CLAUDE_HOME="$BCH" bash -c '. "$1" 2>/dev/null; gate_share' _ "$GATE_LIB")"
expect_eq "S.18 …and the other home's own share file was not written (33)" "33" "$(sed -n 1p "$BCH/bionic/share")"

section "§WIDTH — the width a whole run takes is the share's room, floored (wave-32 T2; D1)"
gw_of() {
  printf '%s\n' "$1" > "$CLAUDE_CONFIG_DIR/bionic/share"
  env BIONIC_PROBE_CORES="$2" bash -c '. "$1" 2>/dev/null; gate_width' _ "$GATE_LIB"
}
expect_eq "WD.1 share 92 on 8 cores: 7 workers (7.36, floored)" "7" "$(gw_of 92 8)"
expect_eq "WD.2 share 100 on 8 cores: 8 workers" "8" "$(gw_of 100 8)"
expect_eq "WD.3 share 50 on 8 cores: 4 workers" "4" "$(gw_of 50 8)"
expect_eq "WD.4 share 1 on 8 cores: floored at 1, never 0" "1" "$(gw_of 1 8)"
expect_eq "WD.5 the cores are read, not assumed: share 92 on 64 cores is 58" "58" "$(gw_of 92 64)"
expect_eq "WD.6 an unreadable share is the default's room: 92 on 8 cores, 7" "7" "$(gw_of bogus 8)"
expect_eq "WD.7 share 92, reserve 1, 8 cores: 6 workers (6.36, floored)" "6" \
  "$(printf '1\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"; gw_of 92 8; printf '0\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve")"

gc() {
  env BIONIC_PROBE_CORES="$1" bash -c '. "$1" 2>/dev/null; _gate_cores' _ "$GATE_LIB"
}
expect_eq "GC.1 8, 0 and a word planted as the cores read 8, 1 and 1" "8 1 1" "$(gc 8) $(gc 0) $(gc many)"
gr() {
  env BIONIC_PROBE_CORES="$1" bash -c '. "$1" 2>/dev/null; gate_reserve_ok "$2" && echo ok || echo no' _ "$GATE_LIB" "$2"
}
expect_eq "GC.2 a reserve of 8 fits 8 cores and 9 does not; on 0 planted (read 1) 1 fits and 2 does not" "ok no ok no" \
  "$(gr 8 8) $(gr 8 9) $(gr 0 1) $(gr 0 2)"
expect_eq "GC.3 on 0 planted cores the share's room is 1, the floor" "1" \
  "$(printf '0\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"; printf '100\n' > "$CLAUDE_CONFIG_DIR/bionic/share"; env BIONIC_PROBE_CORES=0 bash -c '. "$1" 2>/dev/null; _gate_share_cores' _ "$GATE_LIB")"

# gate_width_ask <landing>: how many runners that landing may start now; every landing is answered by the room alone.
# Planted: 8 cores at share 92, 7.36 of room.
section "§WIDTH-ASK — the gate answers how many runners a landing may start (D21, D22; AC-6.1)"
wask() { ( . "$GATE_LIB" 2>/dev/null; o="$(gate_width_ask "$@" 2>/dev/null)"; r=$?; printf '%s|%s' "$o" "$r" ); }
share92w() { printf '92\n' > "$CLAUDE_CONFIG_DIR/bionic/share"; }
wa_seq() {
  awk -v p="${PROMISE:-0}" -v l="$1" -v n="$2" 'BEGIN {
    for (k = 1; k <= n; k++) { printf "%s%.2f", (k > 1 ? " " : ""), l + s + p; s += p } }'
}
fresh width-ask
share92w
world_machine 8 8192 30 2.0
expect_eq "WA.1 the gate promises a run resources.sh's suite cost: the promise's cores are the lifted PROMISE" \
  "$PROMISE" "$(want k | cut -d: -f1)"
expect_eq "WA.2 2.0 cores in use, nothing admitted ($(wa_seq 2.0 4) against 7.36): answered 3 (answer|rc)" \
  "3|0" "$(wask LA)"
world_machine 8 8192 30 6.0
expect_eq "WA.3 6.0 cores in use, nothing admitted ($(wa_seq 6.0 1) > 7.36): the oldest landing is answered 0, as the rule says" \
  "0|0" "$(wask LA)"
fresh width-ask-two
share92w
world_machine 8 8192 30 2.0
PLANT_CPU="0:$(pr 2)" BIONIC_GATE_LANDING=LA HOLD=1 ask_bg la1 landing a.test.sh 0; wait_for 20 has la1.rc
la1_id="$(id_of la1)"
expect_eq "WA.4 precondition: landing LA's run is admitted, tagged landing=LA, promised PROMISE (rc|landing|cores)" \
  "0|LA|$PROMISE" "$(rc_of la1)|$(field "$la1_id" landing)|$(field "$la1_id" promise | cut -d: -f2)"
expect_eq "WA.5 LA, one run just admitted: answered 2 (its run counts, though no reading shows it yet)" "2|0" "$(wask LA)"
expect_eq "WA.6 LB, active beside LA, is answered by the room (2), as LA is: LA's own answer is unchanged" "2|0 2|0" "$(wask LB) $(wask LA)"
world_tick 2
BIONIC_GATE_LANDING=LB HOLD=1 ask_bg lb1 landing b.test.sh 0; wait_for 20 has lb1.rc
expect_eq "WA.7 precondition: a run of LB is admitted beside LA's, asked later (rc|asked LA|asked LB)" \
  "0|1000|1002" "$(rc_of lb1)|$(field "$la1_id" asked)|$(field "$(id_of lb1)" asked)"
expect_eq "WA.8 both active: LA is answered by the rule over both runs (1)" "1|0" "$(wask LA)"
expect_eq "WA.9 …and LB, asked later, is answered the same (1)" "1|0" "$(wask LB)"
release la1
expect_eq "WA.10 once LA has finished, its run kept at the suite cost, LB is answered by the room (2), and LA with nothing open is answered it too" "2|0 2|0" "$(wask LB) $(wask LA)"
reap
fresh width-held
share92w
world_machine 8 8192 30 2.0
wwidth() { ( . "$GATE_LIB" 2>/dev/null; _gate_width "$@" 2>/dev/null ); }
BIONIC_GATE_LANDING=LA HOLD=1 ask_bg wh1 landing a.test.sh 0; wait_for 20 has wh1.rc
BIONIC_GATE_LANDING=LA HOLD=1 ask_bg wh2 landing b.test.sh 0; wait_for 20 has wh2.rc
expect_eq "WA.19 two requests of LA admitted: the reading is its answer (1), no older landing, and held 2" "1 - 2" "$(wwidth LA)"
release wh1
expect_eq "WA.20 one of them ended: held is 1 (the ended request is no longer held), the answer 2" "2 - 1" "$(wwidth LA)"
expect_eq "WA.21 a landing with no request of its own holds none: LB is answered by the room (2), no older landing, held 0" "2 - 0" "$(wwidth LB)"
world_machine 8 8192 30 7.0
BIONIC_GATE_LANDING=LA ask_bg wh3 landing c.test.sh 600; wait_for 20 nreq_is 3
expect_eq "WA.22 a request of LA that waits for room is open and not held: held stays 1 beside it" "1" "$(wwidth LA | cut -d' ' -f3)"
reap
fresh width-ask-usage
expect_eq "WA.14 no landing key, or a key with a space in it, is a usage error (rc 2 each)" "|2 |2" "$(wask) $(wask 'a b')"
MWA="$(mutant width-ask)"
anchor file payload/scripts/lib/resources.sh 'CORES_PER_SUITE='
sed -i.bak 's/^CORES_PER_SUITE=[0-9.]*/CORES_PER_SUITE=1.00/' "${MWA%/gate.sh}/resources.sh"
fresh width-ask-mut
share92w
world_machine 8 8192 30 2.0
wask_fresh() { bash -c '. "$1" 2>/dev/null; o="$(gate_width_ask LA 2>/dev/null)"; printf "%s|%s" "$o" "$?"' _ "$1"; }
expect_eq "WA.16 the mutant whose resources.sh says one core a suite runs and promises 1.00, as planted (positive)" "1.00" \
  "$(bash -c '. "$1" 2>/dev/null; _gate_store && _gate_want k 2>/dev/null | cut -d: -f1' _ "$MWA")"
expect_eq "WA.17 …and answers 5 at 2.0 cores in use, not 3: the answer reads resources.sh's cost" "5|0" "$(wask_fresh "$MWA")"
expect_eq "WA.17b the same fresh shell on the shipped gate answers 3 (the control)" "3|0" "$(wask_fresh "$GATE")"
fresh width-ask-room
printf '100\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
world_machine 8192 65536 30 0.0
expect_eq "WA.18 share 100 on 8192 cores, none in use: answered the room, 8192 cores over the suite cost" \
  "$(awk -v p="$PROMISE" 'BEGIN { print int(8192 / p) }')|0" "$(wask LA)"


# A landing's lease stays until its carrier closes it; a dead carrier's lease is pruned.
section "§LEASE — a landing's lease stays for its window (D22; A-T6-10)"
lopen() { ( . "$GATE_LIB" 2>/dev/null; gate_landing_open "$@" >/dev/null 2>&1; printf '%s' "$?" ); }
lclose() { ( . "$GATE_LIB" 2>/dev/null; gate_landing_close "$@" >/dev/null 2>&1; printf '%s' "$?" ); }
leasef() { printf '%s/leases/%s.lease\n' "$BIONIC_GATE_DIR" "$(printf '%s' "$1" | tr / %)"; }
lfield() { sed -n "s/^$2=//p" "$(leasef "$1")" 2>/dev/null | tail -n 1; }
lhas() { if [ -e "$(leasef "$1")" ]; then echo yes; else echo no; fi; }
lopenreq() { state | sed -n 's/.* admitted=\([0-9]*\) waiting=\([0-9]*\) .*/\1+\2/p'; }
LME="$$:$( . "$GATE_LIB" 2>/dev/null; _slots_since "$$" )"
( exit 0 ) & LGONE="$!"; wait "$LGONE" 2>/dev/null
expect_true "LE.0 precondition: the suite's shell is a live carrier with a start time" test -n "${LME#*:}"
expect_true "LE.0b …and the other carrier has exited" dead "$LGONE"
LGONE="$LGONE:0"
fresh lease
share92w
world_machine 8 8192 30 2.0
expect_eq "LE.1 LA's carrier opens its lease: rc 0; the lease names LA, its carrier and its first-ask instant (1000)" \
  "0|LA|$LME|1000" "$(lopen LA "$LME")|$(lfield LA landing)|$(lfield LA carrier)|$(lfield LA first)"
BIONIC_GATE_LANDING=LA HOLD=1 ask_bg le1 landing a.test.sh 0; wait_for 20 has le1.rc
expect_eq "LE.2 precondition: LA's run is admitted, its lease held" "0|yes" "$(rc_of le1)|$(lhas LA)"
world_tick 5
release le1
expect_eq "LE.3 precondition: LA's run has ended, so no request is open (admitted+waiting)" "0+0" "$(lopenreq)"
expect_eq "LE.4 the lease outlasts the run: LA's lease is still on file, its carrier and first-ask instant unchanged" \
  "yes|$LME|1000" "$(lhas LA)|$(lfield LA carrier)|$(lfield LA first)"
world_tick 5
expect_eq "LE.7 a close by a carrier that does not hold LA's lease changes nothing (rc 1, the lease kept)" "1|yes" \
  "$(lclose LA "$LGONE")|$(lhas LA)"
expect_eq "LE.8 LA's carrier closes its lease (published, returned or stalled): rc 0, the file gone" "0|no" \
  "$(lclose LA "$LME")|$(lhas LA)"
fresh lease-dead
share92w
world_machine 8 8192 30 2.0
lopen LA "$LGONE" >/dev/null
expect_eq "LE.11 precondition: a lease is on file for LA whose carrier has exited" "yes|$LGONE" "$(lhas LA)|$(lfield LA carrier)"
expect_eq "LE.13 the scan an ask runs prunes a dead carrier's lease (the ask answered 3)" "3|0|no" "$(wask LB)|$(lhas LA)"
fresh lease-tie
share92w
world_machine 8 8192 30 2.0
lopen LA "$LME" >/dev/null; lopen LB "$LME" >/dev/null
expect_eq "LE.21 two leases opened at one instant take the seq in the order opened (1 then 2)" \
  "1000 1000 1 2" "$(lfield LA first) $(lfield LB first) $(lfield LA seq) $(lfield LB seq)"
fresh lease-usage
expect_eq "LE.24 open with no carrier, with a third argument, of a key that is not a landing key, close with no key: rc 2 each" "2 2 2 2" \
  "$(lopen LA) $(lopen LA "$LME" 600) $(lopen 'a b' "$LME") $(lclose)"
lopen_out() { ( . "$GATE_LIB" 2>/dev/null; gate_landing_open "$@" 2>/dev/null ); }
fresh lease-age
share92w
world_machine 8 8192 30 2.0
expect_eq "LE.28 open prints the lease's age, <first>:<seq>" "1000:1" "$(lopen_out LA "$LME")"
world_tick 10
expect_eq "LE.29 an open of LA's held lease ten seconds on takes its age over: 1000:1, not 1010:2; still carried" \
  "1000:1|$LME" "$(lopen_out LA "$LME")|$(lfield LA carrier)"
lclose LA "$LME" >/dev/null
expect_eq "LE.31 with every lease closed, a fresh open takes the next seq (2), never one given before" "1010:2" \
  "$(lopen_out LB "$LME")"

fresh lease-within
share92w
world_machine 8 8192 30 2.0
lopen LA "$LME" >/dev/null
BIONIC_GATE_LANDING=LA HOLD=1 ask_bg lw1 landing a.test.sh 0; wait_for 20 has lw1.rc
BIONIC_GATE_LANDING=LB HOLD=1 ask_bg lw2 landing b.test.sh 0; wait_for 20 has lw2.rc
expect_eq "LE.32 a landing's run under a held lease records the lease's window (86400) as its within=; LB's run under none records the 0 it asked" \
  "0 0|86400|0" "$(rc_of lw1) $(rc_of lw2)|$(field "$(id_of lw1)" within)|$(field "$(id_of lw2)" within)"
reap

section "§HARD — memory is the hard limit, the processor the soft one (AC-2.2)"
fresh hard
world_machine 8 8192 85 1.0
world_cost k 30
expect_eq "H.1 used 85 under a share of 80, nothing admitted: not admitted (rc 75)" "75" "$(ask_fg h1 work k 0)"
expect_eq "H.3 and holds no admitted line (asked|admitted)" "1000|" "$(field "$(req_of h1)" asked)|$(field "$(req_of h1)" admitted)"
fresh hard2
world_machine 8 8192 30 16
world_cost k 30
ask_bg p1 work k 1; wait_for 20 asked_by p1; world_tick 1
wait_for 20 has p1.rc
expect_eq "H.4 16 busy cores of 8, nothing admitted: the limit holds, it waits out --within 1 (rc 75)" "75" "$(rc_of p1)"
expect_eq "H.5 …its request was taken and holds no admitted line (asked|admitted)" "1000|" "$(field "$(req_of p1)" asked)|$(field "$(req_of p1)" admitted)"
reap
fresh hard3
world_machine 8 8192 30 1.0
HOLD=1 ask_bg u1 work never-seen 0
wait_for 20 has u1.rc
expect_eq "H.6 a command with no cost file anywhere, nothing admitted: admitted" "0" "$(rc_of u1)"
expect_eq "H.7 another unknown command while that one runs is promised the suite cost (wave-33 T1, AC-8.1) and admitted beside it: rc 0" "0" "$(ask_fg u2 work never-seen-2 0)"
release u1
fresh hard4
world_machine 8 8192 30 1.0
world_cost k 30
export BIONIC_PROBE_USED_PCT=-1
HOLD=1 ask_bg m1 work k 0
wait_for 20 has m1.rc
expect_eq "H.8 memory unreadable (-1), nothing admitted: admitted" "0" "$(rc_of m1)"
expect_eq "H.9 memory unreadable while one is admitted: rc 75" "75" "$(ask_fg m2 work k 0)"
release m1
export BIONIC_PROBE_USED_PCT=30
fresh hard5; printf '92\n' > "$CLAUDE_CONFIG_DIR/bionic/share"; world_cost k 30
world_machine 16 8192 93 2.72; HR_F="$(st_f free)"; HR_0="$(ask_fg n0 work k 0)"
world_machine 16 8192 91 2.72; HOLD=1 ask_bg n1 work k 0; wait_for 20 has n1.rc; world_tick 60; world_machine 16 8192 93 2.72
expect_eq "H.12 12 cores free: at 93% of memory over a share of 92 an ask is refused, with nothing admitted and beside one; at 91% it is let in (free|alone at 93|at 91|beside at 93|room at 93)" \
  "12|75|0|75|no" "$HR_F|$HR_0|$(rc_of n1)|$(ask_fg n2 work k 0)|$(room | sed 's/.*room=//')"
release n1
MG="$(mutant ceiling)"
anchor file payload/scripts/lib/gate.sh 'if (r >= 0 && !fits(u, share)) exit 1'
sed -i.bak 's/if (r >= 0 \&\& !fits(u, share)) exit 1/if (r >= 0 \&\& !fits(u, 100)) exit 1/' "$MG"
fresh hard-mut
world_machine 8 8192 85 4.0
world_cost k 30
GATE_LIB="$MG" HOLD=1 ask_bg hm1 work k 0; wait_for 20 has hm1.rc
expect_eq "H.10 the mutant still decides: with one held, a second ask over the processor is refused (rc 75)" "75" \
  "$(GATE_LIB="$MG" ask_fg hm0 work k 0)"
expect_eq "H.11 the mutant admits at 85% used under a share of 80 — the ceiling is the rule" "0" \
  "$(rc_of hm1)"
reap

section "§ROOM — a promise counts until a reading shows it, read alike by the room and an ask (AC-4.1 to AC-4.3, AC-28.1)"
fresh room; world_machine 8 8192 30 0; for n in r1 r2 r3; do HOLD=1 ask_bg "$n" work k 0; wait_for 20 has "$n.rc"; done
world_machine 8 8192 30 2.95; world_clock 1120
expect_eq "RM.1 three admitted ($(rc_of r1)$(rc_of r2)$(rc_of r3)) 120 s ago at $PROMISE, 2.95 cores in use: the reading carries them" "promised=0 room=yes" "$(room)"
world_clock 1005; RM_5="$(room)"; world_clock 1004
expect_eq "RM.2 …admitted 4 s ago, when the reading began a second before they had started up: all three whole, which closes the room; a second later, none" \
  "promised=$(pr 3) room=no|promised=0 room=yes" "$(room)|$RM_5"
mkdir -p "$D/plans"; : > "$D/plans/p.plan.md"; landed_cost "$PROMISE" "$D/plans/p.plan.md"
rm_margin() { world_machine 9 8192 30 "$1"; printf '%s|%s' "$(room --plan "$D/plans/p.plan.md" | sed 's/.*room=//')" "$(ask_fg "$2" work k 0)"; }
expect_eq "RM.3 a newcomer at the margin, landed tasks having cost one suite: gate_room and the ask agree, of 9 cores 0.8 in use no and waits, 0.7 yes and admitted" "no|75 yes|0" "$(rm_margin 0.8 r4) $(rm_margin 0.7 r5)"
fresh roomu; world_machine 8 8192 30 0; for n in u1 u2 u3; do HOLD=1 ask_bg "$n" work k 0; wait_for 20 has "$n.rc"; done; world_clock 1030
printf '1.0\n' > "$D/ub"; expect_eq "RM.4 control: three admitted 30 s ago, 1.0 cores in use: none counts" "promised=0 room=yes" "$(BUSY_FILE="$D/ub" room)"
printf -- '-\n' > "$D/ub"; expect_eq "RM.5 the same three, the cores in use unreadable: every promise counts whole, $(pr 3)" "promised=$(pr 3) room=no" "$(BUSY_FILE="$D/ub" room)"

section "§LONE — the limit holds with nothing admitted, and the order goes first when cores come free (AC-5.2, AC-5.4)"
fresh lone; world_machine 4 4096 30 16; printf '16\n' > "$D/busy"
for a in w1:work w2:work l1:landing; do BUSY_FILE="$D/busy" BIONIC_GATE_LANDING=LL HOLD=1 ask_bg "${a%:*}" "${a#*:}" "${a%:*}.test.sh" 600; wait_for 20 asked_by "${a%:*}"; world_tick 5; done; wait_for 20 looked w1 w2 l1
expect_eq "LO.1 three asks at 16 cores in use, nothing admitted: all wait (rc rc rc|asked asked asked|looked)" "none none none|1000 1005 1010|1015 1015 1015" "$(rc_of w1) $(rc_of w2) $(rc_of l1)|$(field "$(req_of w1)" asked) $(field "$(req_of w2)" asked) $(field "$(req_of l1)" asked)|$(lk w1) $(lk w2) $(lk l1)"
printf '1.0\n' > "$D/busy.tmp" && mv "$D/busy.tmp" "$D/busy"; world_tick 1; wait_for 20 has l1.rc; wait_for 20 looked w1 w2
expect_eq "LO.2 they fall to 1.0: the landing is admitted before the older work asks (l1|w1|w2|looked)" "0|none|none|1016 1016" "$(rc_of l1)|$(rc_of w1)|$(rc_of w2)|$(lk w1) $(lk w2)"
release l1; wait_for 20 has w1.rc; world_tick 1; wait_for 20 looked w2
expect_eq "LO.3 the landing ended: the lower asked= is admitted and the newer waits (w1|w2|looked)" "0|none|1017" "$(rc_of w1)|$(rc_of w2)|$(lk w2)"
reap

admissions() {
  local c="$1" q f
  q="$(awk -v c="$c" 'BEGIN { printf "%g", c * 0.25 }')"
  f="$(awk -v c="$c" 'BEGIN { printf "%g", c * 0.8 }')"
  fresh "adm-$1-$2"
  world_machine "$c" "$2" 50 "$q"
  world_cost k1 60
  world_cost k2 60
  world_cost k3 60
  HOLD=1 ask_bg w1 work k1 0; wait_for 20 has w1.rc
  BIONIC_PROBE_USED_PCT=85 ask_fg w2 work k1 0 >/dev/null
  HOLD=1 ask_bg w3 work k2 0; wait_for 20 has w3.rc
  BIONIC_PROBE_BUSY_CORES="$f" ask_fg w4 work k3 0 >/dev/null
  ADM="$(rc_of w1) $(rc_of w2) $(rc_of w3) $(rc_of w4)"
  touch "$D/w1.go" "$D/w3.go"
}
hard_rows() {
  fresh "hardm-$1-$2"
  world_machine "$1" "$2" 85 1
  world_cost k 30
  ask_fg x1 work k 0 >/dev/null
  world_machine "$1" "$2" 30 "$(( $1 * 2 ))"
  ask_fg x2 work k 0 >/dev/null
  HRD="$(rc_of x1) $(rc_of x2)"
}

section "§NOCONST — no machine constant decides (AC-2.3)"
admissions 6 6144; small="$ADM"
admissions 32 65536; large="$ADM"
hard_rows 4 4096; hsmall="$HRD"
hard_rows 32 65536; hlarge="$HRD"
expect_eq "C.1 a 6-core 6 GB machine decides 0 75 0 75 (4 cores at 80 hold one promise of the suite cost, wave-38 T5)" "0 75 0 75" "$small"
expect_eq "C.2 a 32-core 64 GB machine at the same percentages decides alike" "0 75 0 75" "$large"
expect_eq "C.3 the memory rule on the small machine: 75, then 75 on a processor busy twice over, nothing admitted" "75 75" "$hsmall"
expect_eq "C.4 and alike on the large one" "75 75" "$hlarge"

section "§TWO — several commands never start on one reading (AC-2.4)"
fresh two
world_machine 8 8192 60 4.0
world_cost k 30
HOLD=1 ask_bg t1 work k 0
HOLD=1 ask_bg t2 work k 0
wait_for 20 has t1.rc; wait_for 20 has t2.rc
expect_eq "T.1 both asks were taken" "2" "$(nreq)"
expect_eq "T.2 exactly one of two asks at one instant is admitted" "0 75" \
  "$(printf '%s\n%s\n' "$(rc_of t1)" "$(rc_of t2)" | sort -n | tr '\n' ' ' | sed 's/ $//')"
touch "$D/t1.go" "$D/t2.go"
wait_for 20 has t1.endrc || wait_for 20 has t2.endrc
fresh two-lock
world_machine 8 8192 30 1.0
world_cost k 30
mkdir -p "$BIONIC_GATE_DIR/lock"
sh -c 'exit 0' & deadpid=$!; wait "$deadpid"
printf 'Thu Jan 1 00:00:00 1970\n' > "$BIONIC_GATE_DIR/lock/since"
printf '%s\n' "$deadpid" > "$BIONIC_GATE_DIR/lock/pid"
dead "$deadpid" || no "T.4 the planted lock's holder is dead" "pid $deadpid lives"
expect_eq "T.5 a lock left by a dead holder is taken over: the ask is decided (rc 0)" "0" "$(ask_fg l1 work k 0)"
expect_false "T.6 and the lock is given back" test -d "$BIONIC_GATE_DIR/lock"
# A lock with no pid is a claim in progress, stale past a few seconds; one left by a killed claimer is taken over.
fresh two-lock-taking
world_machine 8 8192 30 1.0
world_cost k 30
mkdir -p "$BIONIC_GATE_DIR/lock"
touch -t 202001010000 "$BIONIC_GATE_DIR/lock"
expect_false "T.7 the planted lock has no pid (the fixture is the killed claimer's)" test -e "$BIONIC_GATE_DIR/lock/pid"
expect_eq "T.8 a lock left with no pid, long past the bound, is taken over: the ask is decided (rc 0)" "0" "$(ask_fg l1 work k 0)"
expect_false "T.9 and the lock is given back, with no steal token left beside it" \
  bash -c 'test -d "$1/lock" || ls -d "$1"/lock.steal* 2>/dev/null | grep -q .' _ "$BIONIC_GATE_DIR"

section "§NUMBER — a wait never ends in a kill, and the number holds its turn (AC-2.6)"
fresh number
world_machine 8 8192 60 5.6
world_cost h 30
world_cost k 30
HOLD=1 ask_bg nh work h 0; wait_for 20 has nh.rc
expect_eq "N.1 the holder is admitted (nothing else admitted)" "0" "$(rc_of nh)"
HOLD=1 ask_bg na work k 3
wait_for 20 asked_by na
na_id="$(req_of na)"
expect_eq "N.2 the timed ask took a number at 1000" "1000" "$(field "$na_id" asked)"
world_tick 2; wait_for 20 looked na
expect_eq "N.4 at 1002 it decided and is still waiting (rc|looked)" "none|1002" "$(rc_of na)|$(lk na)"
world_tick 1
wait_for 20 has na.rc
expect_eq "N.5 at 1003 it exits 75, not 124" "75" "$(rc_of na)"
expect_eq "N.6 nothing ran: its request holds no admitted line (asked|admitted)" "1000|" "$(field "$na_id" asked)|$(field "$na_id" admitted)"
world_tick 5
HOLD=1 ask_bg nb work k 600
wait_for 20 nreq_is 3
expect_eq "N.8 a later number is taken at 1008" "1008" "$(field "$(req_of nb)" asked)"
rm -f "$D/na.rc" "$D/na.id" "$D/na.pid"
HOLD=1 ask_bg na work k 600
wait_for 20 has na.pid
wait_for 20 resumed "$na_id" na
expect_eq "N.9 the next ask by the same who for the same key resumes the same number" "3" "$(nreq)"
release nh
wait_for 20 has na.rc
expect_eq "N.10 when room appears the resumed number is admitted" "0" "$(rc_of na)"
expect_eq "N.11 it is the number first taken" "${na_id:-none}" "$(id_of na)"
expect_false "N.12 the later number is still waiting" has nb.rc
expect_eq "N.13 and holds no admitted line (asked|admitted)" "1008|" "$(field "$(req_of nb)" asked)|$(field "$(req_of nb)" admitted)"

AF_T="$WORLD_ROOT/af-tmp"; mkdir -p "$AF_T"
af_stub() {
  env TMPDIR="$2" AF_PROBE="$WORLD_ROOT/af-probe" bash -c '
    . "$1"
    gate_ask() { printf "ID-%s\n" "$*"; [ -f "$GATE_ASK_FILE" ] && echo file > "$AF_PROBE" || echo nofile > "$AF_PROBE"; return 3; }
    case "$2" in
      into) gate_ask_into "$3/f" work k --within 5; rc=$? ;;
      here) gate_ask_here pfx work k --within 5; rc=$? ;;
    esac
    printf "%s|%s|%s|%s\n" "$rc" "$GATE_ASK_ID" "$GATE_ASK_FILE" "$(cat "$AF_PROBE")"
  ' _ "$GATE_LIB" "$1" "$AF_T" 2>&1
}
expect_eq "AF.1 into: the ask's rc and id come back, its file existed while it waited, GATE_ASK_FILE is clear after" \
  "3|ID-work k --within 5||file" "$(af_stub into "$AF_T")"
expect_eq "AF.2 here: the same, over a file made under TMPDIR" "3|ID-work k --within 5||file" "$(af_stub here "$AF_T")"
expect_eq "AF.3 neither leaves a file under TMPDIR (the answers above stand beside it)" "" "$(ls "$AF_T")"
expect_eq "AF.4 here: with no file to be made the ask is made in a subshell, the id and the rc still come back" \
  "3|ID-work k --within 5||nofile" "$(af_stub here "$AF_T/none")"
fresh asf
AF_HOLD="$(env BIONIC_GATE_DIR="$BIONIC_GATE_DIR" CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" BIONIC_GATE_AGENT=afh bash -c '
  . "$1"; gate_ask_here afr work af-real.test.sh --within 5; rc=$?
  printf "%s|%s|%s\n" "$rc" "$GATE_ASK_ID" "$$"; gate_end "$GATE_ASK_ID" 0 >/dev/null' _ "$GATE_LIB" 2>/dev/null)"
AF_ID="$(printf '%s' "$AF_HOLD" | cut -d'|' -f2)"
expect_eq "AF.5 a real ask is admitted (rc 0), and the request it filed is held by the asking shell itself, not a subshell" \
  "0|$(printf '%s' "$AF_HOLD" | cut -d'|' -f3)" "$(printf '%s' "$AF_HOLD" | cut -d'|' -f1)|$(field "$AF_ID" holder | sed 's/:.*//')"

SS_HOME="$(env bash -c '. "$1" 2>/dev/null; printf "%s" "$BIONIC_SUITE_SCRUB"' _ "$REPO_ROOT/payload/scripts/lib/suite.sh")"
SS_DOOR="$(sed -n 's/^  local _n _names="\([^"]*\)"$/\1/p' "$REPO_ROOT/tests/run.sh")"
expect_regex "SS.1 the library names the set: names and families (a name's head, then *), blank-separated" '^[A-Z_]+\*?( [A-Z_]+\*?)+$' "$SS_HOME"
expect_contains "SS.1b …the watch's whole family among them" ' BIONIC_WATCH_* ' " $SS_HOME "
expect_eq "SS.2 the runner reads the library's list and spells none of its own" "1|" \
  "$(/usr/bin/grep -c 'detach_scrub_names "$BIONIC_SUITE_SCRUB"' "$REPO_ROOT/tests/run.sh")|$SS_DOOR"
mkdir -p "$WORLD_ROOT/ss"
printf '%s\n' 'for n in "$@"; do printf "%s=%s " "$n" "$(printenv "$n" || echo unset)"; done' > "$WORLD_ROOT/ss/ss.test.sh"; : > "$WORLD_ROOT/ss/e"
# The library's list is the set: each name gets a value a bash child takes without running otherwise, BASH_ENV an empty
# file, SHELLOPTS the options the same bash starts with, BASH_XTRACEFD fd 9, open on /dev/null in both commands, so the
# library's unset closes a stream the suite does not use; the watch's family is set by two of its names, one the list once
# spelt (PR) and one it never did (KEYS); the probe reads the environment, which holds a name only if the suite inherited it.
SS_NAMES=(BIONIC_WATCH_PR BIONIC_WATCH_KEYS); SS_ENV=(); SS_X=""; SS_U=""
read -r -a SS_ENTRIES <<< "$SS_HOME"
for e in "${SS_ENTRIES[@]}"; do case " ${SS_NAMES[*]} " in *" $e "*) ;; *) case $e in *\*) ;; *) SS_NAMES+=("$e") ;; esac ;; esac; done
for n in "${SS_NAMES[@]}"; do case $n in BASH_ENV) v="$WORLD_ROOT/ss/e" ;; SHELLOPTS) v="$(bash -c 'printf %s "$SHELLOPTS"')" ;; BASH_XTRACEFD) v=9 ;; *) v=x ;; esac
  SS_ENV+=("$n=$v"); SS_X="$SS_X$n=$v "; SS_U="$SS_U$n=unset "; done
SS_BARE="$(cd "$WORLD_ROOT/ss" && env "${SS_ENV[@]}" bash ss.test.sh "${SS_NAMES[@]}" 9>/dev/null)"
SS_SEEN="$(env "${SS_ENV[@]}" bash -c '. "$1" 2>/dev/null; shift; bionic_suite_exec "$@"' _ "$REPO_ROOT/payload/scripts/lib/suite.sh" "$WORLD_ROOT/ss" ss.test.sh "${SS_NAMES[@]}" 9>/dev/null 2>&1)"
expect_eq "SS.3 bare, a suite sees every name of the list set, two of the watch's family among them; started through the library, unset" "$SS_X|$SS_U" "$SS_BARE|$SS_SEEN"

section "§RESUME-KIND — the gate ends what it cannot resume (wave-36 T11; D8, AC-2.1; C2, C3)"
# A request is resumed only by the same who, key AND kind, and only one whose holder handed it back (holder=-, a 75).
newest_req() { ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | grep '^[0-9][0-9]*$' | sort -n | tail -n 1; }
holder_was() {
  case "$(field "$1" holder)" in "$2:"*) return 0 ;; esac
  return 1
}
parked() { grep -q 'waits for its turn' "$D/$1.err" 2>/dev/null; }
fresh resume-kind
world_machine 8 8192 60 4.0
world_cost h 30
world_cost k 30
HOLD=1 ask_bg rh work h 0; wait_for 20 has rh.rc
expect_eq "N.12a precondition: a holder is admitted, so a whole ask waits" "0" "$(rc_of rh)"
BIONIC_GATE_POLL=30 AGENT=rk HOLD=1 ask_bg rw whole k 600
wait_for 20 asked_by rk; wait_for 20 parked rw
rw_id="$(req_of rk)"; rw_pid="$(cat "$D/rw.pid" 2>/dev/null)"
expect_eq "N.12b precondition: the whole ask filed a request that waits (kind|admitted)" "whole|" \
  "$(field "$rw_id" kind)|$(field "$rw_id" admitted)"
kill_tree "$rw_pid"; wait "$rw_pid" 2>/dev/null; wait_for 20 dead "$rw_pid"
expect_true "N.12c precondition: its asker is killed and the request still names it as holder" holder_was "$rw_id" "$rw_pid"
AGENT=rk ask_fg rn work k 0 >/dev/null
rn_id="$(newest_req)"
expect_eq "N.12 AC-2.1 a work ask by the same who for the same key, the whole request's holder dead, takes a fresh number" \
  "3 yes" "$(nreq) $([ -n "$rn_id" ] && [ "$rn_id" != "$rw_id" ] && echo yes || echo no)"
expect_eq "N.12d …which reads kind=work, never the dead request's kind" "work" "$(field "$rn_id" kind)"
expect_eq "N.12e the dead holder's request is ended at that ask: ended=<now> rc=gone (ended|rc)" "1000|gone" \
  "$(field "$rw_id" ended)|$(field "$rw_id" rc)"
expect_match "N.12f gate_list reads it ended" "$rw_id ended kind=whole *rc=gone key=k" \
  "$(glist | grep "^$rw_id ")"
BIONIC_GATE_POLL=30 AGENT=rs HOLD=1 ask_bg rs1 whole k 600
wait_for 20 asked_by rs; wait_for 20 parked rs1
rs_id="$(req_of rs)"; rs_pid="$(cat "$D/rs1.pid" 2>/dev/null)"
kill_tree "$rs_pid"; wait "$rs_pid" 2>/dev/null; wait_for 20 dead "$rs_pid"
expect_true "N.12g precondition: a second whole ask's asker is killed, its request names it" holder_was "$rs_id" "$rs_pid"
AGENT=rs ask_fg rs2 whole k 0 >/dev/null
expect_eq "N.12h the same whole ask by that who takes a fresh number too, and the dead one reads rc=gone (requests|rc|new kind)" \
  "5|gone|whole" "$(nreq)|$(field "$rs_id" rc)|$(field "$(newest_req)" kind)"
cleared_kind_rows() {
  fresh "$2"
  world_machine 8 8192 60 4.0
  world_cost h 30
  world_cost k 30
  GATE_LIB="$1" HOLD=1 ask_bg ch work h 0; wait_for 20 has ch.rc
  GATE_LIB="$1" AGENT=rc ask_fg rc1 whole k 0 >/dev/null
  CK_ID="$(req_of rc)"
  GATE_LIB="$1" AGENT=rc ask_fg rc2 work k 0 >/dev/null
  CK_N1="$(nreq)"; CK_W="$(newest_req)"
  GATE_LIB="$1" AGENT=rc ask_fg rc3 whole k 0 >/dev/null
  CK_N2="$(nreq)"
}
cleared_kind_rows "$GATE" resume-cleared
expect_eq "N.12i precondition: the whole ask returned 75 and its request is nobody's (rc|kind|holder)" "75|whole|-" \
  "$(rc_of rc1)|$(field "$CK_ID" kind)|$(field "$CK_ID" holder)"
expect_eq "N.12j a work ask by the same who for the same key does not resume the cleared whole request: a fresh number, kind=work" \
  "3 work" "$CK_N1 $(field "$CK_W" kind)"
expect_eq "N.12k …and the cleared request is left as it was: kind=whole, holder -, no ended line (kind|holder|ended)" "whole|-|" \
  "$(field "$CK_ID" kind)|$(field "$CK_ID" holder)|$(field "$CK_ID" ended)"
expect_eq "N.12l the who's next whole ask resumes the cleared number: no new request" "3" "$CK_N2"
GE_OUT="$( . "$GATE" 2>/dev/null; gate_end "$CK_W" 143 2>&1; echo "rc=$?")"
expect_eq "N.12m gate_end on a never-admitted id with no --by is refused (rc 2), as before" "rc=2" "${GE_OUT##*$'\n'}"
expect_contains "N.12n …saying it was never admitted, and writes no end" "was never admitted" "$GE_OUT"
expect_eq "N.12o …the request holds no ended line" "" "$(field "$CK_W" ended)"
GE_OUT="$( . "$GATE" 2>/dev/null; gate_end "$CK_W" 143 --by "$WORLD_SID" --why 'parked by a test' 2>&1; echo "rc=$?")"
expect_eq "N.12p gate_end <id> 143 --by <sid> --why <reason> on a never-admitted id is accepted (rc 0)" "rc=0" "${GE_OUT##*$'\n'}"
expect_eq "N.12q …and writes the end with who stopped it and why (ended|rc|by|why)" "1000|143|$WORLD_SID|parked by a test" \
  "$(field "$CK_W" ended)|$(field "$CK_W" rc)|$(field "$CK_W" by)|$(field "$CK_W" why)"
MK="$(mutant resume-kind)"
anchor file payload/scripts/lib/gate.sh 'elif [ -z "$_GATE_ID" ] && [ "$_R_kind" = "$1" ]; then'
sed -i.bak 's/ \&\& \[ "\$_R_kind" = "\$1" \]; then$/; then/' "$MK"
cleared_kind_rows "$MK" resume-cleared-mut
expect_eq "N.12r the mutant (no kind test on resume) still files the whole ask's request" "whole" "$(field "$CK_ID" kind)"
expect_eq "N.12s the mutant hands the work ask the cleared whole request — the kind test is the rule" "2" "$CK_N1"

# A waiter killed with TERM hands its request back (holder=-) before dying, so its next ask resumes its number; SIGKILL
# runs no trap (§RESUME-KIND's N.12 rows).
section "§TERM — a waiter killed with TERM keeps its number for the row's next ask (AC-6.2)"
term_tree() {
  local all="$1" front="$1" next p
  while [ -n "$front" ]; do
    next=""
    for p in $front; do next="$next $(pgrep -P "$p" 2>/dev/null | tr '\n' ' ')"; done
    front="$(echo $next)"; all="$all $front"
  done
  for p in $all; do kill -TERM "$p" 2>/dev/null; done
}
handed_back() { [ "$(field "$1" holder)" = - ]; }
holder_as() {
  case "$(field "$1" holder)" in "$2:"*) echo asker ;; *) field "$1" holder ;; esac
}
term_rows() {
  local pid
  fresh "$2"
  world_machine 8 8192 60 4.0
  world_cost h 30
  world_cost k 30
  GATE_LIB="$1" HOLD=1 ask_bg th work h 0; wait_for 20 has th.rc
  GATE_LIB="$1" AGENT=tl HOLD=1 ask_bg tl1 landing k 600
  wait_for 20 asked_by tl; wait_for 20 parked tl1
  TR_ID="$(req_of tl)"; pid="$(cat "$D/tl1.pid" 2>/dev/null)"
  TR_PRE="$(rc_of th)|$(field "$TR_ID" kind)|$(field "$TR_ID" admitted)|$(holder_as "$TR_ID" "$pid")"
  term_tree "$pid"; wait "$pid" 2>/dev/null; wait_for 20 dead "$pid"
  wait_for 5 handed_back "$TR_ID"
  TR_BACK="$(holder_as "$TR_ID" "$pid")|$(field "$TR_ID" ended)|$(field "$TR_ID" admitted)"
  world_tick 5
  GATE_LIB="$1" AGENT=tl HOLD=1 ask_bg tl2 landing k 600
  wait_for 20 has tl2.pid
  wait_for 20 tl2_placed
  TR_NEXT="$(nreq)|$(field "$TR_ID" asked)|$(field "$TR_ID" rc)"
  release th
  wait_for 20 has tl2.rc
  TR_ADM="$(rc_of tl2)|$(id_of tl2)"
  touch "$D/tl2.go"; wait_for 20 has tl2.endrc
}
tl2_placed() { resumed "$TR_ID" tl2 || nreq_is 3; }
term_rows "$GATE" term
expect_eq "TM.1 precondition: a holder is admitted and the landing's run waits, held by its asker (rc|kind|admitted|holder)" \
  "0|landing||asker" "$TR_PRE"
expect_eq "TM.2 killed with TERM, the waiter hands its request back cleanly: holder -, no ended line, nothing admitted" \
  "-||" "$TR_BACK"
expect_eq "TM.3 the row's next ask under the same key and kind resumes it: no new request, asked kept (requests|asked|rc)" \
  "2|1000|" "$TR_NEXT"
expect_eq "TM.4 when room appears it is admitted under its first number" "0|${TR_ID:-none}" "$TR_ADM"
MTM="$(mutant term)"
anchor file payload/scripts/lib/gate.sh "trap '_GATE_TERMED=1' TERM"
sed -i.bak "/trap '_GATE_TERMED=1' TERM/d" "$MTM"
term_rows "$MTM" term-mut
expect_eq "TM.5 the mutant without the trap runs: its holder is admitted and its landing waits (positive)" \
  "0|landing||asker" "$TR_PRE"
expect_eq "TM.6 …killed with TERM its request still names the dead asker" "asker||" "$TR_BACK"
expect_eq "TM.7 …so the next ask ends it rc=gone and takes a fresh number — the trap is the rule" \
  "3|1000|gone" "$TR_NEXT"
reap

section "§GONE — a wait ends with its store, a world its own"
fresh gone; world_machine 8 8192 60 16
BIONIC_GATE_DIR=$D/s ask_bg g1 work k ''; ask_bg g2 work k ''
go() { rm -rf $D/s; has g1.rc; }; wait_for 20 nreq_is 1; wait_for 20 go
expect_eq "GO.1 gone: 2; kept: waits" "2|none" "$(rc_of g1)|$(rc_of g2)"
we() {
  TMPDIR=$D bash -c 'for f in own-pid world wait; do . "$1/tests/lib/$f.sh"; done; sleep 99 & s=$!; own_pid $s > $WORLD_ROOT/pids
    BIONIC_GATE_POLL=2 bash "$2" ${3%/*} follow_run follow k "" $WORLD_ROOT/ & echo $s $! > $3
    wait_for 20 test -f $WORLD_ROOT/gate/requests/1 && kill -0 $s $! && echo up >> $3; [ ${3##*/} = e ] || kill $$' \
    _ "$REPO_ROOT" $WORLD_ROOT/asker.sh $D/$1 &>/dev/null
  set -- $(cat $D/$1); ps -p $1,$2 >/dev/null || echo $3
}
expect_eq "WE.1 a world ends its own on exit and TERM" "up up" "$(we e) $(we t)"

section "§WHOLE-HOLDER — a whole run holds the machine: admitted alone, nothing is admitted beside it or ahead of it while it waits, and its files run under its admission"
# The follower asks once, as kind whole. The fixture is a real repository; the askers are real processes asking from
# inside it, and WH.7's later work ask comes from another directory, as another project's does.
# fails-when: a whole ask admitted beside another run (WH.3, WH.7); a work ask or a landing admitted beside a whole run
# (WH.2, WH.2f), or ahead of one that waits (WH.7) or that looks and finds no room (WH.8); a file of the run waiting on
# the run itself, or filing a request that is not under it (WH.6).
fresh whole-holder
world_machine 8 8192 30 0.3
world_cost h 30
world_cost k 30
world_cost stop.test.sh 30
WH_P="$D/proj"; mkdir -p "$WH_P"; git -C "$WH_P" init -q
WH_HERE="$(pwd -P)"; cd "$WH_P" || exit 1
AGENT=regression_0123abcd HOLD=1 ask_bg wh1 whole tests/run.sh 0; wait_for 20 has wh1.rc
expect_eq "WH.1 nothing unfinished: regression@<h8>'s whole ask is admitted (rc|kind)" \
  "0|whole" "$(rc_of wh1)|$(field "$(id_of wh1)" kind)"
expect_eq "WH.2 …alone: a work ask beside it waits, and its request is filed (rc|filed)" "75|yes" \
  "$(ask_fg wx work h 0 | tail -n 1)|$(asked_by wx && echo yes || echo no)"
WH_END="$( . "$GATE_LIB" 2>/dev/null; gate_end "$(req_of wx)" 143 --by "$WORLD_SID" --why load; echo "$?")"
expect_eq "WH.2d gate_end --by on the never-admitted work ask ends it, saying who and why (rc|rc=|by|why)" "0|143|$WORLD_SID|load" \
  "$WH_END|$(field "$(req_of wx)" rc)|$(field "$(req_of wx)" by)|$(field "$(req_of wx)" why)"
HOLD=1 ask_bg wq work h 600; BIONIC_GATE_LANDING=LW HOLD=1 ask_bg wl0 landing k 600
wait_for 20 asked_by wq; wait_for 20 asked_by wl0; world_tick 1; wait_for 20 looked wq wl0
WH_BESIDE="$(rc_of wq) $(rc_of wl0)"; release wh1; wait_for 20 has wl0.rc; wait_for 20 has wq.rc
expect_eq "WH.2f a work ask and a landing asked while it runs wait until it ends, then both are admitted (while it runs|after)" \
  "none none|0 0" "$WH_BESIDE|$(rc_of wq) $(rc_of wl0)"
release wq; release wl0
HOLD=1 ask_bg wl landing k 0; wait_for 20 has wl.rc
expect_eq "WH.3-pre a landing is admitted and still running" "0" "$(rc_of wl)"
AGENT=regression_0123abcd ask_fg wh2 whole tests/run.sh 0 >/dev/null
expect_eq "WH.3 while the landing runs the whole ask is not admitted: it waits its turn, its request filed kind whole (rc|kind)" \
  "75|whole" "$(rc_of wh2)|$(field "$(newest_req)" kind)"
release wl
AGENT=regression_0123abcd ask_fg wh3 whole tests/run.sh 0 >/dev/null
expect_eq "WH.4 the landing ended: the same whole ask is admitted" "0" "$(rc_of wh3)"
( . "$GATE_LIB" 2>/dev/null; gate_end "$(id_of wh3)" 0 ) >/dev/null 2>&1
# under_run <asker> <run> -> yes when the asker's own request is marked a file of the run's admission.
under_run() { [ -n "$(id_of "$2")" ] && [ "$(field "$(id_of "$1")" under)" = "$(id_of "$2")" ] && echo yes || echo no; }
# A suite of the whole run, asked by its own name, runs under the run's admission: here the id is not handed down
# (CHILD_ADMIT=-) and the worker is the holder's own child. fails-when: the worker files a request of its own, which
# waits behind its own run.
for WS in stop.test.sh runner-width.test.sh; do
  WSN="ws-${WS%%.*}"
  AGENT=regression_0123abcd HOLD=1 CHILD="$WSN" CHILD_KIND=work CHILD_KEY="$WS" CHILD_ADMIT=- \
    ask_bg "$WSN-run" whole tests/run.sh 0
  wait_for 20 has "$WSN.rc"
  expect_eq "WH.6 $WS, asked by its name inside regression@<h8>'s whole run with no id believed, runs under the run's admission (run rc|suite rc|suite's request is under the run's)" \
    "0|0|yes" "$(rc_of "$WSN-run")|$(rc_of "$WSN")|$(under_run "$WSN" "$WSN-run")"
  release "$WSN-run"
done
HOLD=1 ask_bg r1 work h 0; wait_for 20 has r1.rc; HOLD=1 ask_bg r2 work k 0; wait_for 20 has r2.rc
expect_eq "WH.7-pre the machine has room for two: a second work ask is admitted beside the first" "0 0" "$(rc_of r1) $(rc_of r2)"
release r2; HOLD=1 ask_bg q0 whole follow 600; wait_for 20 asked_by q0; world_tick 1
cd "$D" || exit 1; HOLD=1 ask_bg q1 work h 600; cd "$WH_P" || exit 1
BIONIC_GATE_LANDING=LW HOLD=1 ask_bg q2 landing k 600; wait_for 20 asked_by q1; wait_for 20 asked_by q2
world_tick 1; wait_for 20 looked q0 q1 q2; WH_Q="$(rc_of q0) $(rc_of q1) $(rc_of q2)"
release r1; wait_for 20 has q0.rc; world_tick 1; wait_for 20 looked q1 q2; WH_Q="$WH_Q|$(rc_of q0) $(rc_of q1) $(rc_of q2)"
release q0; wait_for 20 has q1.rc; wait_for 20 has q2.rc
expect_eq "WH.7 a whole ask waits for the one run admitted, and a later work ask from another tree and a later landing wait behind it with room to spare; that run ends, the whole run goes alone, then both (whole work landing: before|during|after)" \
  "none none none|0 none none|0 0 0" "$WH_Q|$(rc_of q0) $(rc_of q1) $(rc_of q2)"
release q1; release q2; busy 16; world_cost k 30
BUSY_FILE="$D/busy" COUNT=1 HOLD=1 ask_bg p0 whole follow 600; wait_for 20 asked_by p0; world_tick 1
COUNT=1 HOLD=1 ask_bg p1 work k 600; wait_for 20 tu_looks p1 8
expect_eq "WH.8 a whole ask that looks and finds no room is not passed by one that finds room, over eight looks (whole|work|its passed=)" \
  "none|none|" "$(rc_of p0)|$(rc_of p1)|$(field "$(req_of p1)" passed)"
busy 0.3; world_tick 1; wait_for 20 has p0.rc; release p0; wait_for 20 has p1.rc
expect_eq "WH.8b room comes: the whole run goes first, then the work ask (whole|work)" "0|0" "$(rc_of p0)|$(rc_of p1)"
release p1
cd "$WH_HERE" || exit 1
reap

section "§ANY-MACHINE — memory limits every file of the run, a store with no costs starts it, and a machine under one file still runs one at a time"
# fails-when: a file admitted over the memory share (AM.1); no promise with no cost kept (AM.2); a lone file waiting for a
# whole core free (AM.3).
fresh am-mem; world_machine 8 8192 70 0.3
HOLD=1 ask_bg m1 follow m1.test.sh 0; wait_for 20 has m1.rc
expect_eq "AM.1 8 GB at 70% used: a file of the run is admitted; a second at 85% waits with cores free, and at 70% is admitted (m1|85%|70%)" \
  "0|75|0" "$(rc_of m1)|$(BIONIC_PROBE_USED_PCT=85 ask_fg m2 follow m2.test.sh 0 | tail -n 1)|$(ask_fg m3 follow m3.test.sh 0 | tail -n 1)"
release m1
fresh am-cold; world_machine 4 4096 30 0.3
HOLD=1 ask_bg n1 follow n1.test.sh 0; wait_for 20 has n1.rc
expect_eq "AM.2 no cost kept, 4 cores at load 0.3 (limit 3.2): the first file is promised the suite cost and admitted, the second waits (rc|promise|second)" \
  "0|0:$PROMISE:0|75" "$(rc_of n1)|$(field "$(id_of n1)" promise)|$(ask_fg n2 follow n2.test.sh 0 | tail -n 1)"
release n1
fresh am-one; world_machine 1 8192 30 0.3
HOLD=1 ask_bg s1 follow s1.test.sh 0; wait_for 20 has s1.rc
AM3="$(rc_of s1)|$(ask_fg s2 follow s2.test.sh 0 | tail -n 1)"; release s1
expect_eq "AM.3 1 core, limit 1 under the promise of $PROMISE, load 0.3: one file is admitted, a second waits, and runs once the first ends (s1|s2|s3)" \
  "0|75|0" "$AM3|$(ask_fg s3 follow s3.test.sh 0 | tail -n 1)"
reap

section "§START-COST — each suite run on the line records starts=, the milliseconds twenty program starts took when it was admitted"
# The runner reads the doctor's own probe once, right after admission, and the verdict line carries the reading. The plant
# is the probe's own seam (BIONIC_DOCTOR_START_MS, one start's milliseconds), so only SC-2 proves the measured path.
# fails-when: starts= is written from the suite's elapsed seconds, from a constant, or not at all.
fresh startcost
world_machine 8 8192 30 0.3
SC_T="$D/tree"; mkdir -p "$SC_T/tests" "$SC_T/.bionic/docs/plans/epic-x"; : > "$SC_T/.bionic/docs/plans/epic-x/wave-x.plan.md"
printf '#!/bin/bash\necho "PASS: a"; echo; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' > "$SC_T/tests/a.test.sh"
git -C "$SC_T" init -q && git -C "$SC_T" add -A && git -C "$SC_T" commit -qm fixture
sc_verdict() {  # <name> [<planted ms>] -> the verdict line the runner's run wrote
  ( [ -z "${2:-}" ] || export BIONIC_DOCTOR_START_MS="$2"
    . "$REPO_ROOT/payload/scripts/lib/line.sh" && bionic_need gate.sh gate_ask || exit 1
    LINE_LOG="$D/$1.log"; cd "$SC_T" && _line_runner a.test.sh "$SC_T" "$LINE_LOG" "$D/$1.res" $$ 2>/dev/null
    _line_prove_end "$D/$1.res" a.test.sh
    _line_verdict_put "$SC_T/.bionic/docs/plans/epic-x/wave-x.plan.md" T1 "$(git rev-parse HEAD)" a.test.sh \
      "$LINE_RESULT" "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null
    tail -n 1 "$(. "$REPO_ROOT/tests/lib/run-log.sh" && run_log "$SC_T/.bionic/docs/plans/epic-x/wave-x.plan.md")" )
}
sc_starts() { printf '%s\n' "$1" | tr '|' '\n' | sed -n 's/^starts=//p'; }
SC_1="$(sc_verdict sc1)"
SC_S1="$(sc_starts "$SC_1")"
expect_contains "SC-0 the runner's run is a green verdict on the line (the fixture runs)" "|result=green|" "$SC_1"
expect_regex "SC-2 the unplanted run's starts= is a whole number above 0, read by the probe" '^[1-9][0-9]*$' "$SC_S1"
SC_2="$(sc_verdict sc2 "$(( ${SC_S1:-0} / 2 ))")"
SC_S2="$(sc_starts "$SC_2")"
expect_eq "SC-1 a run planted at ten times the first's reading records at least five times its starts= (second >= 5 x first)" "yes" \
  "$([ -n "$SC_S1" ] && [ -n "$SC_S2" ] && [ "$SC_S2" -ge $((SC_S1 * 5)) ] && echo yes || echo "no: first=$SC_S1 second=$SC_S2")"
expect_eq "SC-1b …and the plant's reading is the one written: twenty starts of $(( ${SC_S1:-0} / 2 )) ms" "$(( ${SC_S1:-0} / 2 * 20 ))" "$SC_S2"

section "§CARRIED — a worker that carries its run's admission never waits on its own run"
# A worker of an admitted run carries the run's id in BIONIC_GATE_ADMIT; when its believe fails on a busy machine with the
# admission sound (the lock not had in its bound, `ps` answering nothing) a request of its own would wait for its own run.
# The bound is shortened through BIONIC_GATE_LOCK_TRIES; the empty walk is a `ps` on the worker's PATH that answers nothing.
# fails-when: a worker gives up on the lock after one bound, or one whose admission cannot be confirmed
# files a request of its own (or is refused with a line that names no admission), or a landing's ask or
# an ask carrying an ended admission is refused instead of asking as it did.
fresh carried
world_machine 8 8192 30 0.3
CA_PS="$D/ps-empty"; mkdir -p "$CA_PS"; printf '#!/bin/sh\nexit 0\n' > "$CA_PS/ps"; chmod +x "$CA_PS/ps"
expect_regex "CA.0 the system's ps answers this shell's parent (the walk's reader proved)" '^[0-9]+$' "$(ps -o ppid= -p "$$" | tr -d ' ')"
expect_eq "CA.0b …and the planted ps answers nothing, rc 0 (the plant proved)" "|0" "$(PATH="$CA_PS:$PATH" ps -o ppid= -p "$$"; echo "|$?")"
cat > "$WORLD_ROOT/locker.sh" <<'LOCKER'
d="$1"; n="$2"
. "$GATE_LIB" 2>/dev/null
_gate_store && _gate_lock || exit 1
: > "$d/$n.held"
i=0; while [ ! -f "$d/$n.go" ] && [ "$i" -lt 1200 ]; do i=$((i + 1)); sleep 0.05; done
_gate_unlock; : > "$d/$n.done"
LOCKER
lock_hold() {
  bash "$WORLD_ROOT/locker.sh" "$D" "$1" >/dev/null 2>&1 &
  BG="$BG $(own_pid $!)"
  wait_for 20 has "$1.held"
}
ca_missed() { has "$1.rc" || grep -q 'lock was not had in its bound' "$D/$1.err" 2>/dev/null; }
CA_HERE="$(pwd -P)"; cd "$WH_P" || exit 1

CA_N="$(nreq)"
AGENT=regression_89abcdef BIONIC_GATE_LOCK_TRIES=25 HOLD=1 CHILD=ca1 CHILD_KEY=stop.test.sh CHILD_WITHIN=60 \
  CHILD_WAIT="$D/lk1.held" ask_bg ca1-run work a.test.sh 0
wait_for 20 has ca1-run.rc; lock_hold lk1
wait_for 30 ca_missed ca1; touch "$D/lk1.go"; wait_for 30 has ca1.rc
expect_eq "CA.1 a worker that misses the lock's bound keeps asking, and once it has the lock runs under its run's admission (run rc|suite rc|suite's request is under the run's|requests filed)" \
  "0|0|yes|$((CA_N + 2))" "$(rc_of ca1-run)|$(rc_of ca1)|$(under_run ca1 ca1-run)|$(nreq)"
expect_contains "CA.1b …having said once on stderr that it missed the bound" \
  "admission $(id_of ca1-run): the gate's lock was not had in its bound" "$(cat "$D/ca1.err" 2>/dev/null)"
release ca1-run

CA_N="$(nreq)"
AGENT=regression_0123abcd BIONIC_GATE_LOCK_TRIES=25 RUNNER=1 HOLD=1 CHILD=ca2 CHILD_KIND=work CHILD_KEY=stop.test.sh \
  CHILD_WAIT="$D/lk2.held" ask_bg ca2-run whole tests/run.sh 0
wait_for 20 has ca2-run.rc; lock_hold lk2
wait_for 40 has ca2.rc; touch "$D/lk2.go"; wait_for 20 has lk2.done
CA_LINE="carries admission $(id_of ca2-run), admitted and not ended, and cannot confirm it: the gate's lock was not had within 0s"
expect_eq "CA.2 a worker that cannot have the lock within its time limit is refused, filing nothing (run rc|suite rc|requests filed)" \
  "0|75|$((CA_N + 1))" "$(rc_of ca2-run)|$(rc_of ca2)|$(nreq)"
expect_contains "CA.2b …with one line naming the admission it carried and the leg that failed" "$CA_LINE" "$(cat "$D/ca2.err" 2>/dev/null)"
expect_contains "CA.2c …and the runner's gate_refusal prints that line for the suite's verdict" "$CA_LINE" "$(cat "$D/ca2.refusal" 2>/dev/null)"
release ca2-run

CA_N="$(nreq)"
AGENT=regression_0123abcd RUNNER=1 HOLD=1 CHILD=ca3 CHILD_KIND=work CHILD_KEY=stop.test.sh CHILD_PS="$CA_PS" \
  ask_bg ca3-run whole tests/run.sh 0
wait_for 20 has ca3.rc
CA_LINE="carries admission $(id_of ca3-run), admitted and not ended, and cannot confirm it: its holder $(cat "$D/ca3-run.pid" 2>/dev/null) is not this process ($(cat "$D/ca3.pid" 2>/dev/null)) or an ancestor: ps answered nothing"
expect_eq "CA.3 a worker whose ancestor walk reads nothing is refused, filing nothing (run rc|suite rc|requests filed)" \
  "0|75|$((CA_N + 1))" "$(rc_of ca3-run)|$(rc_of ca3)|$(nreq)"
expect_contains "CA.3b …with one line naming the admission, its holder and the walk's empty answer" "$CA_LINE" "$(cat "$D/ca3.err" 2>/dev/null)"
expect_contains "CA.3c …and the runner's gate_refusal prints that line for the suite's verdict" "$CA_LINE" "$(cat "$D/ca3.refusal" 2>/dev/null)"
release ca3-run

CA_N="$(nreq)"
AGENT=regression_0123abcd HOLD=1 CHILD=ca5 CHILD_KIND=landing CHILD_KEY=k CHILD_PS="$CA_PS" ask_bg ca5-run whole tests/run.sh 0
wait_for 20 has ca5.rc
expect_eq "CA.4 control: a landing's ask whose walk reads nothing files its own request and waits its turn (run rc|landing rc|requests filed)" \
  "0|75|$((CA_N + 2))" "$(rc_of ca5-run)|$(rc_of ca5)|$(nreq)"
expect_contains "CA.4b …a wait that ran out, not a refusal" "not admitted within 0s" "$(cat "$D/ca5.err" 2>/dev/null)"
release ca5-run
AGENT=regression_0123abcd ENDFIRST=1 CHILD=ca6 CHILD_KIND=work CHILD_KEY=stop.test.sh CHILD_PS="$CA_PS" ask_bg ca6-run whole tests/run.sh 0
wait_for 20 has ca6.rc
expect_eq "CA.5 control: a worker carrying an ended admission asks as any other and is admitted on a request it holds itself (run rc|suite rc|not the run's id|held by the worker)" \
  "0|0|yes|yes" "$(rc_of ca6-run)|$(rc_of ca6)|$([ -n "$(id_of ca6)" ] && [ "$(id_of ca6)" != "$(id_of ca6-run)" ] && echo yes || echo no)|$(resumed "$(id_of ca6)" ca6 && echo yes || echo no)"
cd "$CA_HERE" || exit 1
reap

section "§FILES — under one admission a run's first file goes in and each later one passes the cores and memory test (AC-28.6)"
# run-of.sh stands for a runner: under the admission of its parent asker it starts one asker a file, each holding until
# <file>.go. The machine is read at 30% and 0.3 cores when the run is admitted, and as each row plants it when its files ask.
# fails-when: a file is let in on the admission alone (FL.1, FL.2, FL.5, FL.6); the run's own promise counts against its
# files, or a file admitted in the same second is not counted (FL.3); a run waits on itself (FL.4) or on another run's
# waiting file (FL.7); a whole ask that waits for the run holds its files back (FL.8); a waiting file is refused for the
# time it waited (FL.9).
cat > "$WORLD_ROOT/run-of.sh" <<'RUNOF'
d="$1"; run="$2"; shift 2
unset WORK CHILD AGENT
[ "${NO_ID:-}" = 1 ] && unset BIONIC_GATE_ADMIT || export BIONIC_GATE_ADMIT="$(cat "$d/$run.id")"
for f in "$@"; do HOLD=1 bash "$WORLD_ROOT/asker.sh" "$d" "$f" work "$f.test.sh" "${WITHIN-600}" >/dev/null 2>&1 & done
wait
RUNOF
run_of() {  # <run> <kind> <env words> <file>... -> an admitted <run> whose files ask under <env words>
  local run="$1" kind="$2" envs="$3"; shift 3
  HOLD=1 WORK="env $envs bash '$WORLD_ROOT/run-of.sh' '$D' $run $*" ask_bg "$run" "$kind" tests/run.sh 0
  wait_for 20 has "$run.rc"
}
fl_in() { local f o=''; for f in "$@"; do [ "$(rc_of "$f")" != 0 ] || has "$f.go" || o="$o$f "; done; printf '%s' "$o"; }  # files running
fl_n() { fl_in "$@" | wc -w | tr -d ' '; }
fl_is() { local n="$1"; shift; [ "$(fl_n "$@")" = "$n" ]; }
fl_settle() { local f; for f in "$@"; do wait_for 20 asked_by "$f"; done; world_tick 1; wait_for 20 looked "$@"; }
fl_drain() {  # <file>... -> each running file released in turn until none is left; `<most at once> <ended 0>`
  local f most=0 n i=0
  while [ "$i" -lt 8 ]; do
    n="$(fl_n "$@")"; [ "$n" -gt "$most" ] && most="$n"
    for f in $(fl_in "$@"); do release "$f"; break; done
    world_tick 1; wait_for 20 looked "$@"; i=$((i + 1))
  done
  n=0; for f in "$@"; do [ "$(cat "$D/$f.endrc" 2>/dev/null)" != 0 ] || n=$((n + 1)); done
  printf '%s %s' "$most" "$n"
}
FL_HERE="$(pwd -P)"; cd "$WH_P" || exit 1

fresh fl-mem; world_machine 8 8192 30 0.3
run_of run whole 'BIONIC_PROBE_USED_PCT=99 WITHIN=' f1 f2 f3 f4; fl_settle f1 f2 f3 f4
expect_eq "FL.1 a whole run admitted, memory then at 99% used: of four files one runs and three wait (run rc|running|waiting)" \
  "0|1|3" "$(rc_of run)|$(fl_n f1 f2 f3 f4)|$(st_f waiting)"
world_tick 86400; wait_for 20 looked f1 f2 f3 f4
expect_eq "FL.9 …and no limit counts a file's wait: after a day by the planted clock the three still wait, none refused (running|waiting|refused)" \
  "1|3|0" "$(fl_n f1 f2 f3 f4)|$(st_f waiting)|$(grep -l '^75$' "$D"/f?.rc 2>/dev/null | grep -c .)"
expect_eq "FL.4 …and the run never waits on itself: as each file ends the next goes in, all four ran, one at a time (most|ended 0)" \
  "1 4" "$(fl_drain f1 f2 f3 f4)"

fresh fl-cores; world_machine 8 8192 30 0.3
run_of run whole 'BIONIC_PROBE_BUSY_CORES=16' f1 f2 f3; fl_settle f1 f2 f3
expect_eq "FL.2 …the same with 16 cores in use of 8: one file runs, two wait (running|waiting)" \
  "1|2" "$(fl_n f1 f2 f3)|$(st_f waiting)"

fresh fl-same; world_machine 8 8192 30 0.3
run_of run whole 'BIONIC_PROBE_BUSY_CORES=3.0' f1 f2 f3 f4; fl_settle f1 f2 f3 f4
FL3="$(fl_n f1 f2 f3 f4)"; world_tick 10; wait_for 20 fl_is 4 f1 f2 f3 f4
expect_eq "FL.3 room for two at 3.0 cores in use, four files asking in one second: two run, each counted at its promise from its admission; once a reading shows them the other two go in (in one second|after the reading)" \
  "2|4" "$FL3|$(fl_n f1 f2 f3 f4)"

fresh fl-work; world_machine 8 8192 30 0.3
run_of run work 'BIONIC_PROBE_USED_PCT=99' f1 f2 f3; fl_settle f1 f2 f3
expect_eq "FL.5 an agent's run, admitted as work, is held to the same: one file runs, two wait (running|waiting)" \
  "1|2" "$(fl_n f1 f2 f3)|$(st_f waiting)"

fresh fl-noid; world_machine 8 8192 30 0.3
run_of run whole 'BIONIC_PROBE_USED_PCT=99 NO_ID=1' f1 f2 f3; fl_settle f1 f2 f3
expect_eq "FL.6 files that carry no id and are found under the run by their ancestry are held to the same (running|waiting)" \
  "1|2" "$(fl_n f1 f2 f3)|$(st_f waiting)"

fresh fl-two; world_machine 8 8192 30 0.3
run_of ra work 'BIONIC_PROBE_USED_PCT=99' a1 a2; run_of rb work 'BIONIC_PROBE_USED_PCT=99' b1; fl_settle a1 a2 b1
expect_eq "FL.7 two runs at 99% used: the second run's first file goes in past the first run's waiting file (running of the first|of the second)" \
  "1|1" "$(fl_n a1 a2)|$(fl_n b1)"

fresh fl-whole; world_machine 8 8192 30 0.3
HOLD=1 WORK="until [ -e '$D/go-files' ]; do sleep 0.05; done; bash '$WORLD_ROOT/run-of.sh' '$D' run f1 f2" \
  ask_bg run work tests/run.sh 0; wait_for 20 has run.rc
HOLD=1 ask_bg wq whole tests/run.sh 600; wait_for 20 asked_by wq; : > "$D/go-files"; fl_settle f1 f2
expect_eq "FL.8 a whole ask that waits for this run does not hold back its files (running|the whole ask)" \
  "2|none" "$(fl_n f1 f2)|$(rc_of wq)"
cd "$FL_HERE" || exit 1
reap

section "§COST — a run's cores ride its cost line, and the next ask is promised them (AC-3.1 to AC-3.5)"
fresh cost; world_machine 8 8192 30 0; CO_D="$D/proj"; mkdir -p "$CO_D"
CO_CMD='i=0; while [ $i -lt 400000 ]; do i=$((i+1)); done; printf "1001\n" > "$BIONIC_NOW_FILE.t" && mv "$BIONIC_NOW_FILE.t" "$BIONIC_NOW_FILE"'
( cd "$CO_D" && bash "$REPO_ROOT/payload/scripts/booked.sh" --suites cpu.test.sh -- "$CO_CMD" ) >/dev/null 2>&1
expect_true "CO.1 booked.sh over a loop of about a processor-second, one second long, writes a fourth field of at least 0.5 ($(cat "$(costf cpu.test.sh "$CO_D")" 2>/dev/null))" \
  awk -F: 'END { exit !(NR == 1 && NF == 4 && $1 == 1 && $4 + 0 >= 0.5) }' "$(costf cpu.test.sh "$CO_D")"
world_cost_cores k 30 5.8 6.0 13.0
printf '30:1000:1\n30:1001:1\n30:1002:1\n' > "$(costf old)"
expect_eq "CO.2 kept cores 5.8, 6.0 and 13.0 promise 6.0, the largest at or under twice their median; three-field lines promise the prior, their seconds read" \
  "6.0:30:0 $PROMISE:30:0" "$(want k) $(want old)"
world_clock 1000; for co in 400:p1 0.01:p2; do PLANT_CPU="${co%:*}" HOLD=1 ask_bg "${co#*:}" work "${co#*:}" 0; wait_for 20 has "${co#*:}.rc"; world_tick 10; release "${co#*:}"; done
expect_eq "CO.3 a planted 400 s of processor over 10 s on 8 cores writes 8, the machine; 0.01 s writes 0.1, the floor" \
  "10:1010:0:8 10:1020:0:0.1" "$(cat "$(costf p1)") $(cat "$(costf p2)")"
PLANT_CPU=30:40 HOLD=1 ask_bg p3 work p3 0; wait_for 20 has p3.rc; world_tick 10; release p3
expect_eq "CO.4 30 s at the ask and 40 s at the end over 10 s writes 1: the polls before admission are not the run's" "10:1030:0:1" "$(cat "$(costf p3)")"
printf '92\n' > "$CLAUDE_CONFIG_DIR/bionic/share"; printf '1\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"; world_cost_cores hv 30 7.5 7.5 7.5; world_cost_cores m3 30 3.0 3.0 3.0
ask_fg c5a work hv 0 >/dev/null; ask_fg c5b work m3 0 >/dev/null; world_machine 8 8192 30 2.0; ask_fg c5c work hv 0 >/dev/null
expect_eq "CO.5 kept 7.5 past share 92 reserve 1 (6.36), nothing admitted, is admitted on its whole promise at busy 0 and at 2.0; kept 3.0 promises 3.0 (rc|promise)" \
  "0|0:7.5:30 0|0:7.5:30 0|0:3.0:30" "$(for a in c5a c5c c5b; do printf '%s|%s ' "$(rc_of $a)" "$(field "$(id_of $a)" promise)"; done | sed 's/ $//')"
world_machine 8 8192 30 0; sv() { ( set -u; . "$GATE_LIB" 2>/dev/null; _gate_store && _gate_want hv; [ -z "${1:-}" ] || echo "$1" >&2 ) 2>"$D/pr.err"; }
expect_eq "CO.5b the promise read under set -u on kept 7.5 prints the whole promise and nothing on stderr (promise|stderr)" "7.5:30:0|" "$(sv)|$(cat "$D/pr.err")"
expect_eq "CO.5c …and the stderr read is not vacuous: a planted line reads back (promise|stderr)" "7.5:30:0|planted" "$(sv planted)|$(cat "$D/pr.err")"
world_machine 8 8192 30 0.5; HOLD=1 ask_bg c6h work hv 99999; wait_for 5 has c6h.rc; world_tick 120
expect_eq "CO.6 a light key asked behind it while it holds, its promise two minutes old and showing, is admitted (heavy|light rc)" "0|0" "$(rc_of c6h)|$(ask_fg c6l work lt 0 | tail -n 1)"
reap
fresh cost-whole; world_machine 8 8192 30 0
PLANT_CPU=400 HOLD=1 ask_bg w whole follow 0; wait_for 20 has w.rc; world_tick 10; release w
expect_eq "CO.7 a whole run of 400 s of processor over 10 s keeps its seconds and no cores, so what no key names is still promised the suite cost, not a whole run's (cost line|cores)" \
  "10:1010:0:|$PROMISE" "$(cat "$(costf follow)")|$( . "$GATE_LIB" 2>/dev/null; _gate_store; _gate_cores_for work )"
reap

section "§CLASS — a browser run is promised the free room, and a work ask waits beside it (AC-2.1, AC-2.2, AC-3.3)"
fresh class; printf '92\n' > "$CLAUDE_CONFIG_DIR/bionic/share"; printf '1\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"
world_machine 8 8192 30 2.0
CLASS=browser ask_fg cb1 work pw 0 >/dev/null; ask_fg cw1 whole tests/run.sh 0 >/dev/null
expect_eq "CL.1 at busy 2.0, nothing admitted, a browser ask on a fresh key and a whole ask are promised the free room, 4 (rc|class|promise ×2)" \
  "0|browser|0:4:0 0|0:4:0" "$(rc_of cb1)|$(field "$(id_of cb1)" class)|$(field "$(id_of cb1)" promise) $(rc_of cw1)|$(field "$(id_of cw1)" promise)"
world_machine 8 8192 30 0; world_tick 120
CLASS=browser HOLD=1 ask_bg cb2 work pw 0; wait_for 20 has cb2.rc
expect_eq "CL.2 at busy 0 the browser ask is promised the width, 6, and a work ask beside it waits (rc|promise|work rc)" \
  "0|0:6:0|75" "$(rc_of cb2)|$(field "$(id_of cb2)" promise)|$(ask_fg cw2 work k 0 | tail -n 1)"
printf '0\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"
reap

section "§LOAD-COST — a run is promised the load its measured cores add, whatever room is free, and what no key names the middle of the kept costs (AC-26.3, AC-26.4)"
lcp() { want "$1" | cut -d: -f1,2; }   # <key> -> <cores>:<seconds>
lc_run() {  # <name> <key> — measured 1.5 cores over a minute, admitted at load 2.0 with nothing admitted, ended at 5.0
  world_machine 8 8192 30 2.0; printf '2.0\n' > "$D/busy"; world_cost_cores "$2" 60 1.5 1.5 1.5
  BUSY_FILE="$D/busy" PLANT_CPU=0:90 HOLD=1 ask_bg "$1" work "$2" 0; wait_for 20 has "$1.rc"; world_tick 60; printf '5.0\n' > "$D/busy"
}
fresh lc; lc_run l1 lk; release l1
expect_eq "LC1 a run of 1.5 cores, admitted idle at load 2.0, ends a minute on at 5.0: the store keeps the cores in use with nothing of ours, the ratio (5.0 - 2.0) / 1.5 and the cores (without ours|ratios|cores)" \
  "2.0|2|1.5" "$(cut -d' ' -f3 "$BIONIC_GATE_DIR/hold")|$(cat "$BIONIC_GATE_DIR/ratios" 2>/dev/null)|$(tail -n 1 "$(costf lk)" | cut -d: -f4)"
world_machine 8 8192 30 5.4
expect_eq "LC2 its key is next promised 1.5 at the factor 2, so 3, with a room of 1 free (promise)" "3:60" "$(lcp lk)"
world_machine 8 8192 30 0
lc_mid() { ( . "$GATE_LIB" 2>/dev/null; _gate_store && _gate_cores_for landing ); }
expect_eq "LC3 a landing's run, no key of its own kept, is promised that key's 3, the only one kept; so is an open writer, with no task landed" \
  "3|promised=3 room=yes" "$(lc_mid)|$(room --owed 1)"
world_cost_cores lt 30 0.5 0.5 0.5; HOLD=1 ask_bg l0 work lt 0; wait_for 20 has l0.rc; world_tick 60; world_machine 8 8192 30 5.4
expect_eq "LC2b …so at load 5.4, a light run admitted beside it, it waits, and at 3.4 it is admitted on that 3 (light rc|rc rc|promise)" \
  "0|75 0|0:3:60" "$(rc_of l0)|$(ask_fg l2 work lk 0) $(world_machine 8 8192 30 3.4; ask_fg l3 work lk 0)|$(field "$(id_of l3)" promise)"
release l0
fresh lc4; world_machine 8 8192 30 0; for k in ka:0.5 kb:2.0; do world_cost_cores "${k%:*}" 30 "${k#*:}"; done
PLANT_CPU=0:40 HOLD=1 ask_bg c4 work kc 0; wait_for 20 has c4.rc; world_tick 10; release c4
expect_eq "LC4 two keys kept at 0.5 and 2.0, and a run ended at 4.0: what no key names is promised their middle, 2" "2" "$(lc_mid)"
fresh lc4e; world_machine 8 8192 30 0
expect_eq "LC4b none kept: the fixed figure, $PROMISE" "$PROMISE" "$(lc_mid)"
fresh lc5; world_machine 8 8192 30 0; world_cost_cores hv 30 7.5 7.5 7.5
HOLD=1 ask_bg g1 work lt 0; wait_for 20 has g1.rc
expect_eq "LC5 kept 7.5, over the limit of 6.4: beside an admitted light run it waits, promised whole (light rc|rc|promise)" \
  "0|75|7.5:30" "$(rc_of g1)|$(ask_fg g2 work hv 0)|$(lcp hv)"
release g1
expect_eq "LC5b …with nothing admitted or ahead of it, it is admitted alone on that promise, never starved (rc|promise)" \
  "0|0:7.5:30" "$(ask_fg g3 work hv 0)|$(field "$(id_of g3)" promise)"
world_machine 8 8192 30 6.6
expect_eq "LC5c …and with the load past the limit it waits for the load to fall, as any ask does (rc)" "75" "$(ask_fg g4 work hv 0)"
fresh lc5d; world_machine 8 8192 30 5.0; world_cost_cores mid 30 3.0 3.0 3.0
expect_eq "LC5d kept 3.0, under the limit and over the 1 core free, nothing admitted: admitted as the room allows, its kept promise whole (rc|promise)" \
  "0|0:3.0:30" "$(ask_fg g5 work mid 0)|$(field "$(id_of g5)" promise)"
fresh lc6; world_machine 8 8192 30 0; world_cost_cores kf 30 1.5 1.5 1.5
lc_k() { printf "$1" > "$BIONIC_GATE_DIR/ratios"; ( . "$GATE_LIB" 2>/dev/null; _gate_store && _gate_factor_put ); lcp kf; }
expect_eq "LC6 the factor is the kept ratios' median, 1 to 3, and 1 with none: on kept 1.5, ratios 0.5 0.4; 2.0 2.4 9; 9 9; none" \
  "1.5:30 3.6:30 4.5:30 1.5:30" "$(lc_k '0.5\n0.4\n') $(lc_k '2.0\n2.4\n9\n') $(lc_k '9\n9\n') $(lc_k '')"
fresh lc6k; lc_run k1 kk; for i in $(seq 60); do echo 1; done > "$BIONIC_GATE_DIR/ratios"; release k1
expect_eq "LC6b sixty ratios kept and one more taken: sixty stay, the newest last (lines|last)" \
  "60|2" "$(wc -l < "$BIONIC_GATE_DIR/ratios" | tr -d ' ')|$(tail -n 1 "$BIONIC_GATE_DIR/ratios")"
lc_rs() { cat "$BIONIC_GATE_DIR/ratios" 2>/dev/null | paste -sd, -; }
fresh lc6z; world_machine 8 8192 30 2.0; printf '2.0\n' > "$D/busy"
BUSY_FILE="$D/busy" HOLD=1 ask_bg z0 work kz 0; wait_for 20 has z0.rc; printf '5.0\n' > "$D/busy"; release z0; R0="$(lc_rs)"
lc_run z1 kz; release z1
expect_eq "LC6c a run ended in the second it was admitted carries no cores and leaves no ratio; the next, a minute long, leaves 2 (after the first|after the second)" \
  "|2" "$R0|$(lc_rs)"
fresh lc6i; lc_run i1 ki; rm "$BIONIC_GATE_DIR/hold"; release i1; R0="$(lc_rs)"; world_tick 5
lc_run i2 ki; release i2
expect_eq "LC6d with no figure kept for the cores in use without ours a run's end leaves no ratio; the next, its figure kept at admission, leaves 2 (after the first|after the second)" \
  "|2" "$R0|$(lc_rs)"
reap

section "§REAPED — a landing's run the gate finds killed is a run fact in its run's log"
# fails-when: the scan ends a killed landing run with no ev=run rc=137 in the log beside its record, or writes one for a
# killed run that names no record.
fresh reaped; kp="$(sleep 30 >/dev/null 2>&1 & echo $!)"; kill "$kp" 2>/dev/null; RP_REC="$D/rec/run.log"
mkdir -p "$BIONIC_GATE_DIR/requests"; for i in 1 2; do { printf 'key=a.test.sh\nkind=landing\nwho=w\ntree=%s\nasked=1000\nholder=%s:x\nlanding=L1\nadmitted=1000\n' \
  "$D" "$kp"; [ "$i" = 2 ] || printf 'record=%s\n' "$RP_REC"; } > "$BIONIC_GATE_DIR/requests/$i"; done; state >/dev/null
expect_eq "RP.1 both killed requests are ended rc=137, and the record's log holds the one run line, rc=137, of the request naming it, no landing record beside it" \
  "137 137|run/v1|ev=run|rc=137|key=a.test.sh|kind=landing|tree=$D|landing=L1|request=1|run.log" \
  "$(field 1 rc) $(field 2 rc)|$(sed 's/|at=[^|]*$//' "${RP_REC%/*}/run.log" 2>/dev/null)|$(ls "${RP_REC%/*}" 2>/dev/null | paste -sd' ' -)"

section "§PASS — a walk reads the store in one pass, each request's fields as its reader takes them"
# fails-when: a walk reads each request's lines in the shell, or the pass takes a field otherwise than `_gate_read`.
fresh pass; P="$BIONIC_GATE_DIR/requests"; mkdir -p "$P"
for i in $(seq 1 30); do printf 'key=k%s\nkind=work\nwho=w:a\nasked=900\nholder=-\npeak=1\nended=950\nrc=0\nload=1' "$i" > "$P/$i"; done
printf 'key=a\nkey=b\nwho=w:z\n' > "$P/31"
PS_L="$( . "$GATE_LIB" 2>/dev/null; PS4='+ '; { set -x; gate_list; set +x; } 2>"$D/x" | wc -l )"
PS_R="$(grep -c 'read -r' "$D/x")"
expect_eq "PS.1 gate_list lists the 31 requests, reading at most three times a request ($PS_R reads)" "31 1" \
  "$(echo $PS_L) $([ "$PS_R" -ge 31 ] && [ "$PS_R" -le 93 ] && echo 1)"
ps_f() { printf '%s,' "$_R_key" "$_R_who" "$_R_ended" "$_R_load"; }
expect_eq "PS.2 the pass takes the fields _gate_read takes, a later line winning and an unknown one ignored; a file gone is unread" \
  "k1,w:a,950,1,b,w:z,,,|k1,w:a,950,1,b,w:z,,,|no 1" "$( . "$GATE_LIB" 2>/dev/null
  for f in "$P/1" "$P/31"; do _gate_read "$f"; ps_f; done; printf '|'
  _gate_pass "$P/1" "$P/31" "$P/no"; while IFS= read -r r; do _gate_take "$r" && ps_f || printf '|%s %s' "${_G_FILE##*/}" "$?"; done <<< "$_G_ROWS")"

section "§GIT-QUIET — a repository a suite makes under tests/run.sh starts no git maintenance"
# fails-when: the runner hands a suite an environment in which a commit past git's loose-object threshold starts `git maintenance run --auto`.
# The nested tree has no gate.sh, so its run asks no gate; the suite's commit writes 303 loose objects under trace2.
gq_tree() {  # <dir> <runner> — a scratch tree whose one suite records loose objects, commit starts and maintenance starts
  mkdir -p "$1/tests/lib" "$1/payload/scripts/lib"
  cp "$2" "$1/tests/run.sh" && cp "$REPO_ROOT/tests/lib/resolve-roots.sh" "$REPO_ROOT/tests/lib/assert.sh" "$1/tests/lib/" \
    && cp "$REPO_ROOT"/payload/scripts/lib/*.sh "$1/payload/scripts/lib/" && rm "$1/payload/scripts/lib/gate.sh"
  cat > "$1/tests/gq.test.sh" <<'SUITE'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
R="$(cd "$(dirname "$0")/.." && pwd -P)/repo"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
git init -q "$R" && mkdir "$R/w" && for i in $(seq 1 300); do echo "$i" > "$R/w/f$i"; done
git -C "$R" add -A && GIT_TRACE2_EVENT="$R.trace" git -C "$R" \
  -c commit.gpgsign=false commit -qm gq
L="$(git -C "$R" count-objects -v | sed -n 's/^count: //p')"
# git is known by the last part of its path: a start line may record the program in full (Apple's git does).
T="$(awk '/"event":"start"/ && /"argv":\["([^"]*\/)?git","-C",[^]]*"commit"/ { c++ } /"event":"child_start"/ && /"argv":\["([^"]*\/)?git","maintenance"/ { m++ }
  END { printf "%d %d", c, m }' "$R.trace")"
case "$T" in *' 0') ;; *) n=0; until [ -n "$(ls "$R/.git/objects/pack/" 2>/dev/null)" ] && [ ! -e "$R/.git/objects/maintenance.lock" ] \
  || [ "$n" -ge 100 ]; do sleep 0.1; n=$((n+1)); done ;; esac
printf '%s %s\n' "$L" "$T" > "$R.seen"
expect_eq "the commit ran" 0 0
finish
SUITE
}
gq_run() {  # <dir> [<bin>] — the nested runner over its one suite, git's own environment cleared first and <bin> ahead on the path; prints rc|loose commits maintenances
  ( cd "$1" && env -u GIT_CONFIG_COUNT -u GIT_CONFIG_PARAMETERS -u BIONIC_GATE_ADMIT -u BIONIC_GATE_DIR \
      BIONIC_BUSY_DIR="$1" PATH="${2:+$2:}$PATH" bash tests/run.sh --only gq.test.sh >"$1/out" 2>&1 ); local rc=$?
  printf '%s|%s' "$rc" "$(cat "$1/repo.seen" 2>/dev/null)"
}
GQ_LINE='export GIT_CONFIG_COUNT=3 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0 GIT_CONFIG_KEY_2=init.defaultBranch GIT_CONFIG_VALUE_2=main'
gq_tree "$WORLD_ROOT/gq" "$REPO_ROOT/tests/run.sh"
# This git starts the real one by its full path, as Apple's does, so the count is held to a full path on every machine.
mkdir "$WORLD_ROOT/gq-bin" && printf '#!/bin/bash\nexec "%s" "$@"\n' "$(command -v git)" > "$WORLD_ROOT/gq-bin/git" && chmod +x "$WORLD_ROOT/gq-bin/git"
expect_eq "GQ.1 under the runner a suite's commit writes 303 loose objects, past git's threshold, and starts no maintenance (rc|loose commits maintenances)" \
  "0|303 1 0" "$(gq_run "$WORLD_ROOT/gq" "$WORLD_ROOT/gq-bin")"
grep -vxF "$GQ_LINE" "$REPO_ROOT/tests/run.sh" > "$WORLD_ROOT/run.mutant.sh"
expect_eq "GQ.2 anchor: the runner states the setting on one line, which the mutant lacks (runner|mutant)" "1|0" \
  "$(grep -cxF "$GQ_LINE" "$REPO_ROOT/tests/run.sh")|$(grep -cxF "$GQ_LINE" "$WORLD_ROOT/run.mutant.sh")"
gq_tree "$WORLD_ROOT/gq-mutant" "$WORLD_ROOT/run.mutant.sh"
expect_eq "GQ.3 mutant: the runner without that line runs the suite, and its commit starts git maintenance (rc|commits maintenances)" \
  "0|1 1" "$(gq_run "$WORLD_ROOT/gq-mutant" | sed 's/|[0-9]* /|/')"
# fails-when: the runner leaves a new repository's first branch to the person's git settings, so a plain `git init` under settings that name trunk makes trunk.
gq_branch() {  # <dir> <runner> — a scratch tree whose one suite makes a repository by a plain git init where the person's settings name trunk, and records its first branch
  gq_tree "$1" "$2"
  cat > "$1/tests/gq.test.sh" <<'SUITE'
#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
R="$(cd "$(dirname "$0")/.." && pwd -P)/repo"
git config --file "$R.gitconfig" init.defaultBranch trunk
export GIT_CONFIG_GLOBAL="$R.gitconfig" GIT_CONFIG_NOSYSTEM=1
git init -q "$R" && git -C "$R" symbolic-ref --short HEAD > "$R.seen"
expect_eq "the repository was made" 0 "$?"
finish
SUITE
}
gq_branch "$WORLD_ROOT/gq-branch" "$REPO_ROOT/tests/run.sh"; gq_branch "$WORLD_ROOT/gq-branch-mutant" "$WORLD_ROOT/run.mutant.sh"
expect_eq "GQ.4 a repository a plain git init makes under the runner has main as its first branch where the person's settings name trunk, and trunk under the runner without that line (runner|mutant)" \
  "0|main|0|trunk" "$(gq_run "$WORLD_ROOT/gq-branch")|$(gq_run "$WORLD_ROOT/gq-branch-mutant")"

section "§RUN-TIMES — each request names the run that asked it and when, and the gate reads a run's ask and admission back"
# fails-when: a resumed request's run is read at the request's own asked= (RT.4 reads 1000); a run with a request never
# admitted reads an admission (RT.3); a request asked with no run names one (RT.0).
run_times() { ( . "$GATE_LIB" 2>/dev/null; gate_run_times "$1"; echo "rc=$?" ) | paste -sd' ' -; }
fresh run-times
world_machine 8 8192 10 0.5
world_cost h 30; world_cost k 30; world_cost k2 30
HOLD=1 ask_bg rth work h 0; wait_for 20 has rth.rc
expect_eq "RT.0 precondition: an ask with no run is admitted, and its request names no run (rc|run)" "0|" \
  "$(rc_of rth)|$(field "$(req_of rth)" run)"
world_clock 1005
BIONIC_GATE_RUN='r1' ask_fg rt1 work k 0 >/dev/null
world_clock 1010
BIONIC_GATE_RUN='r1' ask_fg rt2 work k2 0 >/dev/null
expect_eq "RT.1 precondition: the run's two asks are admitted at 1005 and 1010" "0 0|1005 1010" \
  "$(rc_of rt1) $(rc_of rt2)|$(field "$(req_of rt1)" admitted) $(field "$(req_of rt2)" admitted)"
expect_eq "RT.1b each request names its run and when it asked: <epoch>:<run>" "1005:r1|1010:r1" \
  "$(field "$(req_of rt1)" run)|$(field "$(req_of rt2)" run)"
expect_eq "RT.2 the run's times: its first ask and its last admission" "asked=1005 admitted=1010 rc=0" "$(run_times r1)"
world_clock 1020
BIONIC_GATE_RUN='r2' AGENT=rtw ask_fg rt3 whole k 0 >/dev/null
RT_W="$(req_of rtw)"
expect_eq "RT.3 precondition: a whole ask beside a holder is not admitted (rc|admitted|run)" "75||1020:r2" \
  "$(rc_of rt3)|$(field "$RT_W" admitted)|$(field "$RT_W" run)"
expect_eq "RT.3b …and its run reads its ask and no admission" "asked=1020 rc=0" "$(run_times r2)"
world_clock 1030
BIONIC_GATE_RUN='r3' AGENT=rtw ask_fg rt4 whole k 0 >/dev/null
expect_eq "RT.4 the who's next ask resumes the number and its asked=, the new run named at its own time (request|asked|run)" \
  "$RT_W|1020|1030:r3" "$(req_of rtw)|$(field "$RT_W" asked)|$(field "$RT_W" run)"
expect_eq "RT.4b …so that run reads its own ask, and the earlier run no request" "asked=1030 rc=0|rc=1" "$(run_times r3)|$(run_times r2)"
release rth
expect_eq "RT.5 a run no request names reads nothing (rc 1); an empty name is usage (rc 2)" "rc=1|rc=2" "$(run_times none)|$(run_times '')"

section "§HEAD — only the queue's head asks: a request behind a live head takes no lock and runs no scan"
fresh head
world_machine 8 8192 60 5.6
world_cost h 30; world_cost k 30
HOLD=1 ask_bg hh work h 0; wait_for 20 has hh.rc
for n in q1 q2 q3 q4; do world_tick 1; COUNT=1 HOLD=1 ask_bg "$n" work k 600; wait_for 20 asked_by "$n"; done
# hd_after <name> <what> — <what> lines after its first look
hd_after() { awk -v w="$2" '$1 == "look" { s = 1 } s && $1 == w { c++ } END { print c + 0 }' "$D/$1.count" 2>/dev/null; }
hd_looks() { local n; for n in q1 q2 q3 q4; do [ "$(hd_after "$n" look)" -ge "$1" ] || return 1; done; }
hd_counts() { local n; for n in "$@"; do printf '%s %s|' "$(hd_after "$n" lock)" "$(hd_after "$n" scan)"; done; }
wait_for 20 hd_looks 8
expect_eq "HD.0 the holder is admitted, the four behind it wait (hh|q1 q2 q3 q4)" "0|none none none none" \
  "$(rc_of hh)|$(rc_of q1) $(rc_of q2) $(rc_of q3) $(rc_of q4)"
expect_true "HD.1 the head q1 takes the lock and scans at its looks ($(hd_counts q1))" \
  awk -v c="$(hd_counts q1)" 'BEGIN { split(c, a, /[ |]/); exit !(a[1] >= 5 && a[2] >= 5) }'
expect_eq "HD.2 over eight looks each, q2 q3 q4 behind it take no lock and run no scan (lock scan|…)" "0 0|0 0|0 0|" \
  "$(hd_counts q2 q3 q4)"
world_tick 1; wait_for 20 looked q2 q3 q4
expect_eq "HD.3 each behind the head still writes looked= at the clock" "1005 1005 1005" "$(lk q2) $(lk q3) $(lk q4)"
kill_tree "$(cat "$D/q1.pid")"; wait_for 20 dead "$(cat "$D/q1.pid")"
hd_locked() { [ "$(hd_after q2 lock)" -ge 3 ]; }
wait_for 20 hd_locked
expect_true "HD.4 the head killed, q2 finds it dead and takes the lock ($(hd_counts q2))" hd_locked
hd_c="$(hd_counts q3 q4)"; hd_3="$(hd_after q3 look)"; hd_4="$(hd_after q4 look)"
hd_more() { [ "$(hd_after q3 look)" -ge $((hd_3 + 8)) ] && [ "$(hd_after q4 look)" -ge $((hd_4 + 8)) ]; }
wait_for 20 hd_more
expect_eq "HD.5 q3 and q4 behind the new head q2 take no further lock over eight looks" "$hd_c" "$(hd_counts q3 q4)"
release hh; wait_for 20 has q2.rc
expect_eq "HD.6 the holder ended: q2 is admitted, q3 and q4 wait (q2|q3 q4)" "0|none none" "$(rc_of q2)|$(rc_of q3) $(rc_of q4)"
reap

# plant <id> <kind> <key> <pid> — a waiting request as any version files it, held by <pid>, asked at the clock
plant() {
  mkdir -p "$BIONIC_GATE_DIR/requests"
  printf 'key=%s\nkind=%s\nwho=%s:planted\ntree=%s\nasked=%s\nholder=%s:%s\n' "$3" "$2" "$WORLD_SID" "$D" \
    "$(cat "$BIONIC_NOW_FILE")" "$4" "$(_slots_since "$4")" > "$BIONIC_GATE_DIR/requests/$1"
}
looker() {  # <id> — LK, a live holder that only looks: looked= at the clock each poll, never an admission
  mkdir -p "$BIONIC_GATE_DIR/requests"
  ( while :; do printf 'looked=%s\n' "$(cat "$BIONIC_NOW_FILE")" >> "$BIONIC_GATE_DIR/requests/$1"; sleep 0.05; done ) &
  LK=$!; BG="$BG $(own_pid "$LK")"
}

section "§TURN — a turn not taken is lost: with nothing admitted and room for the asker, a request ahead left unadmitted for three of its looks is passed over, the limits never"
# fails-when: a request ahead that never admits itself holds the asker for ever, or is passed before the asker's third
# look, or while a request is admitted, or with no room for the asker; a request that takes its turn is passed; a dead
# holder is passed instead of ended.
fresh turn-first
world_machine 8 8192 30 0.3; world_cost k 30
looker 1; plant 1 follow f.test.sh "$LK"; world_tick 1
COUNT=1 ask_bg a work k 600; wait_for 20 has a.rc
expect_eq "TU.1 a live request ahead that only looks is passed at the asker's third look, and the asker is admitted (rc|passed=|polls slept)" \
  "0|1|2" "$(rc_of a)|$(field "$(id_of a)" passed)|$(grep -c '^look$' "$D/a.count" 2>/dev/null)"
expect_regex "TU.2 the asker says which request it passed and why" \
  'request 2 passes request 1 \(follow f\.test\.sh\): untaken for three looks, nothing admitted, room for 2' "$(cat "$D/a.err" 2>/dev/null)"
kill_tree "$LK"; wait_for 20 dead "$(cat "$D/a.pid")"
sh -c 'exit 0' & tu_dead=$!; wait "$tu_dead"; plant 3 work d.test.sh "$tu_dead"
sleep 600 & tu_w=$!; BG="$BG $(own_pid "$tu_w")"; plant 4 whole tests/run.sh "$tu_w"
world_tick 1; ask_bg e work k 600; wait_for 20 looked e   # it writes no look: passed at ten units of 2 s, on the clock
for i in $(seq 10); do world_tick 2; wait_for 20 looked e; done; wait_for 20 has e.rc
expect_eq "TU.3 a whole ask filed as v2.12.0 files it, next and never taken, is passed and the asker admitted (rc|its passed= lines)" \
  "0|passed=4" "$(rc_of e)|$(grep '^passed=' "$BIONIC_GATE_DIR/requests/$(id_of e)" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
expect_eq "TU.4 a dead holder is ended as before: the admitted request whose asker exited is reaped (rc=)" "137" "$(field 2 rc)"
reap

fresh turn-room
world_machine 4 4096 30 16; busy 16; world_cost k 30
looker 1; plant 1 follow f.test.sh "$LK"; tu_l1="$LK"; world_tick 1
BUSY_FILE="$D/busy" COUNT=1 HOLD=1 ask_bg a work k 600; wait_for 20 tu_looks a 8
expect_eq "TU.5 no room for the asker: over eight looks it passes nothing and is not admitted (rc|passed=)" \
  "none|" "$(rc_of a)|$(field "$(req_of a)" passed)"
busy 1.0; world_tick 1; wait_for 20 has a.rc
expect_eq "TU.6 room comes and the request ahead stays untaken: it is passed and the asker admitted (rc|passed=)" \
  "0|1" "$(rc_of a)|$(field "$(id_of a)" passed)"
looker 3; plant 3 follow g.test.sh "$LK"; tu_l3="$LK"; world_tick 1
BUSY_FILE="$D/busy" COUNT=1 HOLD=1 ask_bg b work k 600; wait_for 20 tu_looks b 8
expect_eq "TU.7 with a request admitted nothing is passed, however long the wait (b|its passed=|a)" \
  "none||0" "$(rc_of b)|$(field "$(req_of b)" passed)|$(rc_of a)"
world_tick 1; release a; wait_for 20 has b.rc
expect_eq "TU.8 that request ended: the one ahead, still untaken, is passed and the asker admitted (rc|passed=)" \
  "0|3" "$(rc_of b)|$(field "$(id_of b)" passed)"
kill_tree "$tu_l1"; kill_tree "$tu_l3"; busy 16; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg h work k 600; wait_for 20 asked_by h; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg c work k 600; wait_for 20 asked_by c; world_tick 1; release b; wait_for 20 looked h c
busy 3.1; world_tick 1; wait_for 20 has h.rc; wait_for 20 looked c   # room for one: 3.2 less 3.1, a promise at least 0.1
expect_eq "TU.9 a request ahead that takes its turn in time is never passed: it goes first (h|c|c's passed=)" \
  "0|none|" "$(rc_of h)|$(rc_of c)|$(field "$(req_of c)" passed)"
world_tick 1; release h; wait_for 20 has c.rc
expect_eq "TU.10 it ended: the one behind is admitted, never having passed it (c|passed=)" "0|" "$(rc_of c)|$(field "$(id_of c)" passed)"
release c; busy 16; world_tick 1
BUSY_FILE="$D/busy" BIONIC_GATE_POLL=4 COUNT=1 HOLD=1 ask_bg s work k 600; wait_for 20 asked_by s; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg p work k 600; wait_for 20 looked p; tu_n="$(grep -c '^look$' "$D/s.count")"
wait_for 20 tu_looks s $((tu_n + 1)); busy 3.1; world_tick 1   # s has just looked; its next look is its poll of 4 s away
tu_one() { has s.rc || has p.rc; }; wait_for 30 tu_one
expect_eq "TU.11 a head alive, running and slower than three of the asker's looks is waited for: it goes first, never passed (s|p|p's passed=)" \
  "0|none|" "$(rc_of s)|$(rc_of p)|$(field "$(req_of p)" passed)"
release s
reap
stop_tree() { local c; kill -STOP "$1" 2>/dev/null; for c in $(pgrep -P "$1" 2>/dev/null); do stop_tree "$c"; done; }
cont_tree() { local c; for c in $(pgrep -P "$1" 2>/dev/null); do cont_tree "$c"; done; kill -CONT "$1" 2>/dev/null; }
stopped_free() {  # <pid> — its tree stopped while none of it holds the gate's lock; else let run till wait_for's next try
  stop_tree "$1"; { echo $1; pgrep -P $1; } | grep -qx "$(cat $BIONIC_GATE_DIR/lock/pid 2>/dev/null)" || return 0
  cont_tree "$1"; return 1
}

section "§TURN-REAL — askers whose orders differ all end admitted, those that agree keep their order, and a stopped head is passed when the run before it ends"
# A request's order is its asker's own: OLD=1 is a build without the pass, ORDER=work-first the order of a build that
# served work ahead of follow. fails-when: two waits ordered differently wait on each other for ever; an asker passes
# one ahead of it that agrees with it and is passing too; a head whose asker has stopped holds the others for ever.
fresh turn-real
world_machine 8 8192 30 16; busy 16; world_cost k 30
BUSY_FILE="$D/busy" OLD=1 ORDER=work-first HOLD=1 ask_bg y follow f.test.sh 600; wait_for 20 asked_by y; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg x work k 600; wait_for 20 asked_by x; world_tick 1; wait_for 20 looked x y
busy 0.3; world_tick 1; wait_for 20 has x.rc
expect_eq "TR.1 a follow ask whose build serves work first, then a work ask of this one: the work ask passes the follow and is admitted, the other waits (x|y|x's passed=)" \
  "0|none|$(req_of y)" "$(rc_of x)|$(rc_of y)|$(field "$(id_of x)" passed)"
world_tick 1; release x; wait_for 20 has y.rc
expect_eq "TR.2 one side with the pass is enough: once that run ends the other is admitted (y)" "0" "$(rc_of y)"
release y; busy 16; world_tick 1
for a in h1:follow:f1 h2:follow:f2 A:follow:f3 g:work:k; do
  set -- "${a%%:*}" "$(printf '%s' "$a" | cut -d: -f2)" "${a##*:}"
  if [ "${1#h}" != "$1" ]; then BUSY_FILE="$D/busy" ORDER=work-first HOLD=1 ask_bg "$@" 600; else p=0.05; [ "$1" != A ] || p=0.5; BIONIC_GATE_POLL=$p BUSY_FILE="$D/busy" HOLD=1 ask_bg "$@" 600; fi
  wait_for 20 asked_by "$1"; world_tick 1
done; wait_for 20 looked h1 h2 A g
TR_FIRST='' TR_SEQ=''
tr_any() { local n; for n in "$@"; do has "$n.rc" && { TR_FIRST="$n"; return 0; }; done; return 1; }
tr_turns() {  # <name>... — each admitted in its turn, TR_SEQ in that order, and ended, until none is left or admitted
  local n
  while [ "$#" -gt 0 ] && wait_for 20 tr_any "$@"; do
    TR_SEQ="$TR_SEQ $TR_FIRST"; world_tick 1; release "$TR_FIRST"
    # shellcheck disable=SC2046  # the names left, one word each
    set -- $(for n in "$@"; do [ "$n" = "$TR_FIRST" ] || printf '%s ' "$n"; done)
  done
}
busy 0.3; world_tick 1; tr_turns h1 h2 A g
expect_eq "TR.3 h1's and h2's askers serve work first, A's and g's by the time asked: A is admitted before g, the order they agree on (A and g in the order admitted)" \
  "A g" "$(printf '%s\n' $TR_SEQ | grep -x -e A -e g | tr '\n' ' ' | sed 's/ $//')"
expect_eq "TR.4 and all four end admitted (h1|h2|A|g)" "0|0|0|0" "$(rc_of h1)|$(rc_of h2)|$(rc_of A)|$(rc_of g)"
fresh turn-stop
world_machine 8 8192 30 16; world_cost k 30
busy 0.3; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg j work k 600; wait_for 20 has j.rc; busy 16; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg s work k 600; wait_for 20 asked_by s; world_tick 1
BUSY_FILE="$D/busy" HOLD=1 ask_bg t work k 600; wait_for 20 asked_by t; world_tick 1; wait_for 20 looked s t
wait_for 20 stopped_free "$(cat "$D/s.pid")" || no "TR.5 s never stopped"
busy 0.3; world_tick 1; release j; wait_for 20 has t.rc
expect_eq "TR.5 the head's asker stopped while a run held the gate: that run ends, the one behind wakes, passes it and is admitted (j's end|t|t's passed=)" \
  "0|0|$(req_of s)" "$(cat "$D/j.endrc" 2>/dev/null)|$(rc_of t)|$(field "$(id_of t)" passed)"
release t
reap

section "§HEAD-FORM — the head file holds the next id alone on its first line, the line every older reader reads, then how many are admitted; a head with no count sends the waiter to the lock"
# fails-when: the first line holds more than the id, so an older waiter reads no head or another; a one-line head, as
# an older build writes it, keeps this version's waiter off the lock behind a head that may never take its turn.
fresh head-form
world_machine 8 8192 60 4.0; world_cost h 30; world_cost k 30
HOLD=1 ask_bg hh work h 0; wait_for 20 has hh.rc
for n in f1 f2; do world_tick 1; COUNT=1 HOLD=1 ask_bg "$n" work k 600; wait_for 20 asked_by "$n"; done
hf_looks() { [ "$(hd_after f2 look)" -ge "$1" ]; }
wait_for 20 hf_looks 4
expect_eq "HF.1 a run admitted and two waiting: the first line, as an older reader reads it, is the next id alone, then the count (first|second)" \
  "$(req_of f1)|1" "$( { read -r a; read -r b; } < "$BIONIC_GATE_DIR/head"; printf '%s|%s' "$a" "$b")"
wait_for 20 stopped_free "$(cat "$D/f1.pid")"
hf_c="$(hd_after f2 lock)"; hf_n="$(hd_after f2 look)"; wait_for 20 hf_looks $((hf_n + 8))
expect_eq "HF.2 behind that head, its asker stopped, f2 takes no lock over eight looks (locks)" "$hf_c" "$(hd_after f2 lock)"
printf '%s\n' "$(req_of f1)" > "$BIONIC_GATE_DIR/head"
hf_lock() { [ "$(hd_after f2 lock)" -gt "$hf_c" ]; }
wait_for 20 hf_lock
expect_true "HF.3 the head rewritten as an older build writes it, one line and no count: f2 takes the lock ($(hd_after f2 lock) after $hf_c)" hf_lock
cont_tree "$(cat "$D/f1.pid")"
release hh
reap

# rs_in — the library, its _gate_pass writing the ids it reads to $D/rs.ids; rs_scan — a gate_state: "<count>|<state>"
rs_in() {
  . "$GATE_LIB" 2>/dev/null; eval "_r_pass() $(declare -f _gate_pass | sed 1d)"
  _gate_pass() { printf '%s\n' "${@##*/}" >> "$D/rs.ids"; _r_pass "$@"; }; : > "$D/rs.ids"
}
rs_scan() { ( rs_in; gate_state > "$D/rs.out" 2>&1; printf '%s|%s' "$(grep -c . "$D/rs.ids")" "$(cat "$D/rs.out")" ); }
rs_read() { grep -qx "$1" "$D/rs.ids"; }
rs_wait() { rs_scan | sed 's/.* waiting=\([0-9]*\).*/\1/'; }
rs_two() { printf '%s %s' "$(rs_scan | cut -d'|' -f1)" "$(rs_scan | cut -d'|' -f1)"; }
rs_line() { awk -v n="$1" -v t="$2" 'NR == n { $0 = t } 1' "$R" > "$D/r" && mv "$D/r" "$R"; }   # reach's line <n> made <text>
rs_touch() { local t="$1"; shift; TZ=UTC0 touch -t "$( . "$REPO_ROOT/payload/scripts/lib/time.sh"; TZ=UTC0 time_local "$t" %Y%m%d%H%M.%S )" "$@"; }
rs_closed() {  # <from> <to> — closed requests, timed a day ago
  local i; for i in $(seq "$1" "$2"); do printf 'key=c\nkind=work\nwho=w:o\ntree=%s\nasked=800\nholder=-\nadmitted=801\nended=900\nrc=0\n' "$D" > "$P/$i"; done
  rs_touch "$(( $(date +%s) - 86000 ))" $(seq -f "$P/%g" "$1" "$2")
}
rs_live() { sleep 600 & RS_L=$!; BG="$BG $(own_pid "$RS_L")"; plant "$@" "$RS_L"; }   # <id> <kind> <key>, held live

section "§REACH — a scan reads what the last left open and each file written since it began, the whole store when unsure"
# fails-when: every closed request read, or a report unlike a whole read's (RC.2); an unsound reach trusted (RC.1, RC.3 to
# RC.7); a file another build writes, or a coarse disk times early, missed (RC.8, RC.9); no pruning when due (RC.10).
fresh reach
world_machine 8 8192 30 0.5; world_cost k 30
P="$BIONIC_GATE_DIR/requests" R="$BIONIC_GATE_DIR/reach"; mkdir -p "$P"; rs_closed 1 200
printf 'key=e\nkind=work\nwho=w:e\ntree=%s\nasked=980\nholder=-\nadmitted=990\nended=995\nrc=0\n' "$D" > "$P/201"
rs_live 202 work a; printf 'admitted=980\npromise=0:1.5:30\n' >> "$P/202"; rs_live 203 work w
RS_WHOLE="$(rs_scan)"
expect_regex "RC.1 no reach: read whole, one admitted, one waiting (read|state)" '^203\|.* admitted=1 waiting=1 ' "$RS_WHOLE"
expect_eq "RC.2 then the three open or ended this minute, reported as the whole read (read|state)" "3|${RS_WHOLE#*|}" "$(rs_scan)"
rm "$R"; rs_scan >/dev/null; n=3
for c in unreadable garbled 'naming a file gone' 'a keep old (400 at 500, now 1000)' 'begun after now'; do
  case "$c" in un*) chmod 0 "$R" ;; g*) echo x > "$R" ;; n*) rs_line 4 "$(sed -n 4p "$R") 999" ;; a*) rs_line 2 500 ;; *) rs_line 3 "$(( $(date +%s) + 3600 ))" ;; esac
  expect_eq "RC.$n reach $c: whole, then trusted again (read)" "203 3" "$(BIONIC_GATE_KEEP=400 rs_two)"; n=$((n + 1))
done
rs_live 204 work v; rs_v1="$(rs_wait)"; printf 'ended=%s\nrc=gone\n' "$(cat "$BIONIC_NOW_FILE")" >> "$P/204"
expect_eq "RC.8 filed, then ended, by a build with no reach: counted at the next scan (waiting)" "2 1" "$rs_v1 $(rs_wait)"
RS_T0="$(sed -n 3p "$R")"; rs_live 205 work s; rs_live 206 work t; cp "$P/1" "$P/207"
rs_touch "$RS_T0" "$P/205"; rs_touch "$((RS_T0 - 1))" "$P/206"; rs_touch "$((RS_T0 - 10))" "$P/207"; RS_9="$(rs_wait)"
expect_eq "RC.9 written since the last scan, timed its second and one before as a coarse disk may: read (read|waiting)" \
  "yes yes|3" "$(rs_read 205 && echo yes) $(rs_read 206 && echo yes)|$RS_9"
expect_false "RC.9b a closed request timed ten seconds before is not read (207)" rs_read 207
world_tick 86400
expect_eq "RC.10 a keep on: read whole, the closed past it pruned (read|left)" "207|5" "$(rs_scan | cut -d'|' -f1)|$(nreq)"
reap

section "§QUEUE — waiting costs one look a poll, a look skips closed requests, the named head goes at its next poll, a stopped one is passed"
# fails-when: every waiter not behind looks each poll (QU.1, QU.2); a look reads the closed (QU.3); the named head waits
# past its next poll (QU.4); a stopped head holds the rest past 3N polls, N those waiting less the head (QU.5).
fresh queue; P="$BIONIC_GATE_DIR/requests"
world_machine 4 4096 30 16; busy 16; world_cost k 30
QN=30; for i in $(seq 1 "$QN"); do BUSY_FILE="$D/busy" COUNT=1 HOLD=1 ask_bg "w$i" work k 600; done
qu_in() { [ "$(nreq)" -ge "$QN" ]; }
qu_sum() { cat "$D"/w*.count 2>/dev/null | grep -c "^$1\$"; }
qu_from() { QL="$(qu_sum lock)" QP="$(qu_sum look)"; }
qu_polls() { [ $(( $(qu_sum look) - QP )) -ge $(( QN * $1 )) ]; }
qu_rate() {  # the locks a poll since qu_from, within 0.5 to 4
  awk -v l=$(( $(qu_sum lock) - QL )) -v p=$(( $(qu_sum look) - QP )) -v n="$QN" 'BEGIN { r = p ? l * n / p : 99; printf "%.1f", r; exit !(r >= 0.5 && r <= 4) }'
}
qu_look() {  # <id> — the requests one look under the lock reads
  local t=$((SECONDS + QN * 4)); : > $D/q.l; until [ -s $D/q.l ]; do [ $SECONDS -lt $t ] || return
    ( rs_in; _gate_store && _gate_lock || exit 1; _gate_decide "$1" >/dev/null 2>&1; _gate_unlock
      grep -c . "$D/rs.ids" ) >> $D/q.l; done; cat $D/q.l
}
qu_name() { local i; for i in $(seq 1 "$QN"); do [ "$(req_of "w$i")" != "$1" ] || echo "w$i"; done; }
qu_to() {  # <name> <n> — yes when its last look under the lock came within <n> polls of its line count in qu.at
  awk -v n="$(awk -v f="$D/$1.count" '$2 == f { print $1 }' "$D/qu.at")" -v b="$2" 'NR > n + 0 && /^look$/ { c++ }
    NR > n + 0 && /^scan$/ { s = c + 0; z = 1 } END { if (z && s <= b) print "yes" }' "$D/$1.count" 2>/dev/null
}
qu_room() {  # room for one, the line count taken with it under the lock: a decision under way would read the new load
  ( . "$GATE_LIB" 2>/dev/null; _gate_store || exit 1; until _gate_lock; do :; done   # and leave no scan past the count
    wc -l "$D"/w*.count > "$D/qu.at"; busy 3.1; world_tick 1; _gate_unlock )
}
wait_for 60 qu_in; qu_from; wait_for 120 qu_polls 30   # each has looked with all thirty filed
qu_from; wait_for 60 qu_polls 10; QU_R1="$(qu_rate)"
expect_true "QU.1 thirty waiting, none admitted, no room: about two locks a poll, the head's and one ($QU_R1)" qu_rate
QU_ID="$(req_of "w$QN")"; QU_B="$(qu_look "$QU_ID")"; rs_closed 1001 3000
qu_from; wait_for 60 qu_polls 10; QU_R2="$(qu_rate)"
expect_true "QU.2 the same with two thousand closed kept ($QU_R2)" qu_rate
QU_A="$(qu_look "$QU_ID")"
expect_regex "QU.3a a look reads the open, and two thousand closed are kept beside them" '^[1-9][0-9]*\|2000$' "$QU_B|$(ls "$P" | grep -c '^[1-3]...$')"
expect_eq "QU.3 a look reads as many with the closed kept, and none of them" "$QU_B" "$QU_A"
read -r QU_H < "$BIONIC_GATE_DIR/head"; QU_HN="$(qu_name "$QU_H")"
qu_room; wait_for $((QN * 4)) has "$QU_HN.rc"   # room for one: 3.2 less 3.1
expect_eq "QU.4 room for one: the head named ($QU_HN) is admitted at its next poll (rc|at most one)" "0|yes" "$(rc_of "$QU_HN")|$(qu_to "$QU_HN" 1)"
busy 16; world_tick 1
QU_S="$(for i in $(seq 1 "$QN"); do [ "w$i" = "$QU_HN" ] || req_of "w$i"; echo; done | grep . | sort -n | head -n 1)"; QU_SN="$(qu_name "$QU_S")"
# A look reads the cores in use before it takes the lock: one that read 3.1 decides before the room is given back.
wait_for 60 tu_looks "$QU_SN" $(($(grep -c '^look$' "$D/$QU_SN.count") + 2)); release "$QU_HN"
wait_for 20 stopped_free "$(cat "$D/$QU_SN.pid")" || no "QU.5 $QU_SN never stopped"
QU_W=$(( QN - 2 )); qu_room   # N: waiting, less the head
qu_any() { local i; for i in $(seq 1 "$QN"); do [ "w$i" != "$QU_HN" ] && [ "w$i" != "$QU_SN" ] && has "w$i.rc" && { QU_P="w$i"; return 0; }; done; return 1; }
QU_P=''; wait_for $((QN * 6)) qu_any
expect_eq "QU.5 the next head ($QU_SN) stopped: passed, one admitted within 3N polls, N $QU_W (rc|passed=|within)" \
  "0|$QU_S|yes" "$(rc_of "$QU_P")|$(field "$(id_of "$QU_P")" passed)|$(qu_to "$QU_P" $(( 3 * QU_W + 3 )))"
cont_tree "$(cat "$D/$QU_SN.pid")"
reap

section "§QUIET — the machine is quiet when what runs on it fits in the cores the share leaves to other programs, or in one core"
# fails-when: a machine over what is left reads quiet, one within it busy, an unread one quiet, or the words name no
# program; where the share leaves under one core, a little in use reads busy, so a due run never starts and the hold it
# keeps on new agents never ends (GQ.3 to GQ.5, GQ.7, GQ.8), or a busy machine reads quiet there; the one core taken
# where the share leaves more (GQ.6).
fresh quiet
gq_bin() { mkdir -p "$D/bin"; printf '#!/bin/bash\n%s\n' "$2" > "$D/bin/$1"; chmod +x "$D/bin/$1"; }   # <program> <what it does>
gq_ps() { gq_bin ps "$1"; }
gq_read() { ( . "$GATE_LIB" 2>/dev/null; PATH="$D/bin:$PATH"; BIONIC_PROBE_CORES="$1" BIONIC_PROBE_BUSY_CORES="$2" gate_idle; printf '%s:%s' "$?" "$GATE_BUSY" ); }   # <cores> <busy>
gq_idle() { gq_read 8 "$1"; }
gq_ps "printf ' 250.0 /A b/c d\\n 12.0 x\\n 7.0 c d\\n 1.0 y\\n'"
GQ_LEFT="$( . "$GATE_LIB" 2>/dev/null; BIONIC_PROBE_CORES=8 _gate_share_cores | awk '{ printf "%.2f", 8 - $1 }')"
expect_eq "GQ.1 a tenth of a core under what is left reads quiet; a tenth of a core over it reads busy, naming the most used by name, summed" \
  "0:|1:$(awk -v l="$GQ_LEFT" 'BEGIN { printf "%.1f cores are in use where %.1f", l + 0.1, l }') are left beside it; the most: c d 2.6, x 0.1" \
  "$(gq_idle "$(awk -v l="$GQ_LEFT" 'BEGIN { print l - 0.1 }')")|$(gq_idle "$(awk -v l="$GQ_LEFT" 'BEGIN { print l + 0.1 }')")"
# gq_at <cores> <share> <reserve> <busy> -> gate_idle's rc and words on that machine under those settings; `-` no file
gq_set() {  # <file> <value>
  if [ "$2" = - ]; then rm -f "$CLAUDE_CONFIG_DIR/bionic/$1"; else printf '%s\n' "$2" > "$CLAUDE_CONFIG_DIR/bionic/$1"; fi
}
gq_at() { gq_set share "$2"; gq_set reserve "$3"; gq_read "$1" "$4"; }
gq_said() { printf '1:%s cores are in use where %s are left beside it; the most: c d 2.6, x 0.1' "$1" "$2"; }   # <in use> <left>
expect_eq "GQ.3 eight cores, a share of 100 and no reserve leave nothing: up to one core in use reads quiet, over it busy (0.3|1|1.1|7)" \
  "0:|0:|$(gq_said 1.1 1.0)|$(gq_said 7.0 1.0)" "$(gq_at 8 100 0 0.3)|$(gq_at 8 100 0 1)|$(gq_at 8 100 0 1.1)|$(gq_at 8 100 0 7)"
expect_eq "GQ.4 one core leaves nothing beside the queue at a share of 80 and a reserve of 1: the same floor (0.3|1.1)" \
  "0:|$(gq_said 1.1 1.0)" "$(gq_at 1 80 1 0.3)|$(gq_at 1 80 1 1.1)"
expect_eq "GQ.5 a share of 98 and no reserve leaves a part of a core, 0.16 of eight: still one core (0.3|1.1)" \
  "0:|$(gq_said 1.1 1.0)" "$(gq_at 8 98 0 0.3)|$(gq_at 8 98 0 1.1)"
expect_eq "GQ.6 the default share and reserve leave 2.12 of fourteen cores, more than one, and that is the bound (2.1|2.2)" \
  "0:|$(gq_said 2.2 2.1)" "$(gq_at 14 - - 2.1)|$(gq_at 14 - - 2.2)"
gq_bin iostat "exit 1"
gq_unread() { gq_bin uname "echo $1"; ( export BIONIC_BUSY_DIR="$D/$1" BIONIC_PROBE_PROC="$D/none"; gq_idle "" ); }   # <system>
expect_eq "GQ.2 a machine whose cores in use cannot be read is not quiet, whatever its programs add up to (macOS|Linux)" \
  "1:the load cannot be read|1:the load cannot be read" "$(gq_unread Darwin)|$(gq_unread Linux)"

# fails-when: one reading of a run over the bound is let pass (GQ.9), or the run's own use counts against it, wholly or by more or
# less than the part of the reading the run covers, or is taken off a reading it never touched (GQ.10); the work a run leaves
# behind voids it, or hides the reading before it (GQ.11); a run nobody read before or after reads quiet (GQ.12).
gq_set share 100; gq_set reserve 0   # one core left
gq_w() {  # "<start> <end> <settled> <processor seconds>" "<from> <to> <cores>"... -> `quiet`, or the cores named
  local a="$1" r; shift
  printf '%s x y 2.0\n' "$@" > "$D/readings"
  # shellcheck disable=SC2086  # four words
  r="$( . "$GATE_LIB" 2>/dev/null; BIONIC_PROBE_CORES=8 gate_watched "$D/readings" $a; printf '%s:%s' "$?" "$GATE_BUSY" )"
  case "$r" in 0:) echo quiet ;; "1:"*" are left beside it; the most: x y 2.0") r="${r#1:}"; echo "${r%% *}" ;; *) echo "${r#1:}" ;; esac
}
GQ_4="10 14 14 4"   # four seconds of one core
expect_eq "GQ.9 a run whose every reading is within the bound is quiet; one reading over it, before, during or after, is busy by that one" \
  "quiet|1.2|2.2|1.3" "$(gq_w "$GQ_4" "8 10 0.5" "10 12 1.5" "12 14 1.5" "14 16 0.5")|$(gq_w "$GQ_4" "8 10 1.2" "10 12 1.5" "12 14 1.5" "14 16 0.5"
  )|$(gq_w "$GQ_4" "8 10 0.5" "10 12 3.2" "12 14 1.5" "14 16 0.5")|$(gq_w "$GQ_4" "8 10 0.5" "10 12 1.5" "12 14 1.5" "14 16 1.3")"
expect_eq "GQ.10 a run over half a reading has half its share taken off (1.4 and 1.7 in use), and one that used more than was read leaves nothing" \
  "quiet|1.2|quiet" "$(gq_w "10 11 11 1" "8 10 0" "10 12 1.4" "12 14 0")|$(gq_w "10 11 11 1" "8 10 0" "10 12 1.7" "12 14 0")|$(gq_w "$GQ_4" "8 10 0" "10 14 0.2" "14 16 0")"
expect_eq "GQ.11 what runs from the end until the copy has settled is the run's own work; with nothing left behind the same reading counts, and so does one mostly the run's" \
  "quiet|4.8|4.5" "$(gq_w "10 12.4 20 2.4" "8 10 0" "10 12 1.5" "12 14 5" "14 16 5" "20 22 0")|$(gq_w "10 12.4 12.41 2.4" "8 10 0" "10 12 1.5" "12 14 5" "14 16 0"
  )|$(gq_w "10 13.6 20 3.6" "8 10 0" "10 12 1.5" "12 14 5.3" "20 22 0")"
expect_eq "GQ.12 a run with no reading before it, none after it, or one that could not be read, is not quiet" \
  "the load cannot be read|the load cannot be read|the load cannot be read" \
  "$(gq_w "$GQ_4" "10 12 1" "12 14 1" "14 16 0")|$(gq_w "$GQ_4" "8 10 0" "10 12 1" "12 14 1")|$(gq_w "$GQ_4" "8 10 0" "10 12 -" "12 14 1" "14 16 0")"
gq_set share 80; gq_set reserve 0
# fails-when: two readings overlap, or a pinned one, which takes no time, spins; the watcher outlives a starter that was killed (GQ.13).
gq_bin starter "PATH='$D/bin':\$PATH; . '$GATE_LIB'; gate_watch > '$D/watched' & echo \$! > '$D/watcher'; i=0; until [ \"\$(grep -c . '$D/watched')\" -ge 4 ] || [ \$((i += 1)) -gt 400 ]; do sleep 0.05; done; kill -9 \$\$"
BIONIC_PROBE_BUSY_CORES=3 "$(ht_newest_bash)" "$D/bin/starter" 2>/dev/null
gq_gone() { ! kill -0 "$(cat "$D/watcher")" 2>/dev/null; }
expect_eq "GQ.13 the readings follow end to end, each named and at the pinned figure, and the watcher ends with a starter that was killed" "3 c d 2.6, x 0.1|0|ended" \
  "$(cut -d' ' -f3- "$D/watched" | sort -u)|$(awk 'NR > 1 && $1 < e { n++ } { e = $2; if (e - $1 < 0.05) n++ } END { print n + 0 }' "$D/watched")|$(wait_for 10 gq_gone && echo ended)"

# gq_world <name> -> a planted repository with one commit of code past its base and no agent open, where that one unproven
# version makes a whole run due; the whole command notes the version it ran in $D/<name>.ran
gq_world() {
  local r p f
  r="$( . "$REPO_ROOT/payload/scripts/lib/roster.sh" && . "$REPO_ROOT/tests/lib/seal-fixture.sh" && world_repo )" || return 1
  p="$(gq_plan "$r")"
  awk -v b="$(git -C "$r" rev-parse HEAD)" 'NR == 2 { print "regression: 1"; print "base-sha: " b } { print }' "$p" > "$p.t" && mv "$p.t" "$p" || return 1
  ( . "$REPO_ROOT/tests/lib/run-log.sh" && . "$REPO_ROOT/tests/lib/seal-fixture.sh" && seal_fixture "$p" "$(run_log "$p")" ) || return 1
  mkdir -p "$r/ci" && printf 'git rev-parse HEAD >> "%s/%s.ran"\n' "$D" "$1" > "$r/ci/all.sh" || return 1
  git -C "$r" add ci && git -C "$r" commit -qm "fixture: the whole command" || return 1
  printf 'regression-command: bash ci/all.sh\n' > "$r/.bionic/config.yaml"
  for f in "$r"/.bionic/tmp/roster-*.state; do : > "$f"; done
  printf '%s' "$r"
}
gq_plan() { printf '%s/.bionic/docs/plans/epic-x/wave-x.plan.md' "$1"; }
gq_hold() { ( . "$REPO_ROOT/payload/scripts/lib/follow.sh"; follow_hold "$(gq_plan "$1")"; printf '%s:%s' "$?" "$FOLLOW_HOLD" ); }   # <root>
gq_start() { ( . "$REPO_ROOT/payload/scripts/lib/follow.sh"; BIONIC_PROBE_BUSY_CORES="$2" follow_ensure "$(gq_plan "$1")"; printf '%s' "$?" ); }   # <root> <busy>
gq_ran() { paste -sd, - 2>/dev/null < "$D/$1.ran"; }   # <name> -> the versions the whole command ran
gq_ended() { /usr/bin/grep -q '^followed ' "$1/.bionic/docs/record/wave-x/line/follow.log" 2>/dev/null; }
gq_whole() {  # <name> <cores> <share> <reserve> -> hold|start busy|ran|start quiet|ran|result|hold, the version run last
  local r h a b c d e
  gq_set share "$3"; gq_set reserve "$4"; world_machine "$2" 8192 30 0.3
  r="$(gq_world "$1")" || return 1
  h="$(git -C "$r" rev-parse HEAD)"
  a="$(gq_hold "$r")"; b="$(gq_start "$r" 1.1)"; c="$(gq_ran "$1")"
  d="$(gq_start "$r" 0.3)"; [ "$d" != 0 ] || wait_for 30 gq_ended "$r"
  e="$( . "$REPO_ROOT/payload/scripts/lib/follow.sh"; follow_result "$(gq_plan "$r")" "$h" | cut -f1 )"
  printf '%s|%s|%s|%s|%s|%s|%s' "$a" "$b" "$c" "$d" "$(gq_ran "$1" | sed "s/^$h\$/the due version/")" "$e" "$(gq_hold "$r")"
}
GQ_RUN="0:due|1||0|the due version|green|1:"
expect_eq "GQ.7 a whole run due on eight cores at a share of 100 and no reserve: a busy machine starts nothing, a little in use starts it, and its written result ends the hold (hold|start at 1.1|ran|start at 0.3|ran|result|hold)" \
  "$GQ_RUN" "$(gq_whole gq7 8 100 0)"
expect_eq "GQ.8 …and on one core" "$GQ_RUN" "$(gq_whole gq8 1 80 1)"
gq_set share 80; gq_set reserve 0

section "§ONE-READING — the cores in use are measured once for all who ask within two seconds, and the quiet check reads that figure"
# fails-when: an asker measures for itself, or the quiet check adds up ps (OR.1); the queue, the room for an agent or the
# quiet check measures for itself (OR.2), or a second ask of one shell does (OR.2b); a system's counters are misread, or an idle machine reads full (OR.3); a claim whose
# maker died or froze is waited on (OR.4); a pinned figure is measured, or has no span (OR.5); a figure kept while one asker
# took the claim, or took it over, is measured again or written over (OR.6); of two who find one claim stale, the later
# drops the claim the first has just taken (OR.7).
fresh one; world_machine 10 8192 30 9; world_cost k 30
or_ask() { ( . "$GATE_LIB" 2>/dev/null; unset BIONIC_PROBE_BUSY_CORES; PATH="$D/bin:$PATH"; export BIONIC_BUSY_DIR="$D/m" BIONIC_PROBE_PROC="$D"; "$@" ); }
or_quiet() { gate_idle; printf '%s' "${GATE_BUSY%% where*}"; }
gq_ps "echo 100.0 x"; gq_bin uname "echo Darwin"
# Each measuring finds three cores more in use than the last, from four.
gq_bin iostat "echo x >> '$D/n'; sleep 0.5; printf ' cpu\n us sy id\n 90 10  0\n%3d 10 50\n' \$((30 * \$(grep -c . '$D/n')))"
or_ask _res_busy_cores > "$D/a" & OR_A=$!; or_ask _res_busy_cores > "$D/b"; wait "$OR_A"; world_tick 2
OR_Q="$(or_ask or_quiet)"; world_tick 1
expect_eq "OR.1 two ask at once and the quiet check two seconds on: one figure, measured once; a second later it is measured again" \
  "4.00|4.00|4.0 cores are in use|7.00|2" "$(cat "$D/a")|$(cat "$D/b")|$OR_Q|$(or_ask _res_busy_cores)|$(grep -c . "$D/n")"
or_three() {   # the queue, the room for an agent and the quiet check, in that order
  local id q; id="$(gate_ask work k --within 0)"; gate_end "$id" 0
  gate_room > "$D/room"; q="$(or_quiet)"
  printf '%s %s %s, ' "$(field "$id" load)" "$(sed 's/.* busy=\([^ ]*\).*/\1/' "$D/room")" "${q%% *}"
}
rm -r "$D/m" "$D/n"; OR_T="$(or_ask or_three)"; world_tick 3; OR_T="$OR_T$(or_ask or_three)"
expect_eq "OR.2 the figure moves by three at each measuring: the queue, the room for an agent and the quiet check give one, and one again three seconds on (AC-28.6)" \
  "4.00 4.00 4.0, 7.00 7.00 7.0, |2" "$OR_T|$(grep -c . "$D/n")"
or_once() {   # two seconds have passed by each later ask, thirty by none
  . "$REPO_ROOT/payload/scripts/lib/fill.sh" 2>/dev/null; _res_busy_once
  world_tick 9; gate_room > "$D/room"; world_tick 9; fill_gate_width 1 0 2 >/dev/null; world_tick 9; gate_width_ask l >/dev/null
  printf '%s|%s|%s' "$(sed 's/.* busy=\([^ ]*\).*/\1/' "$D/room")" "$(gate_state | sed 's/.* busy=\([^ ]*\).*/\1/')" "$(or_quiet)"
}
rm -r "$D/m" "$D/n"
OR_T="$(or_ask or_once)"; world_tick 31
expect_eq "OR.2b a shell that takes the figure first gives it to every later ask for room, and the quiet check, the figure past two seconds old, takes its own; a shell with none states it as unread and measures nothing" \
  "4.00|4.00|7.0 cores are in use|2 -|2" "$OR_T|$(grep -c . "$D/n") $(or_ask gate_state | sed 's/.* busy=\([^ ]*\).*/\1/')|$(grep -c . "$D/n")"

# fails-when: a yes waits for a reading while one of thirty seconds stands, or takes an older one (FA.1); a no rests on an older
# figure, or a command measures for each no (FA.2); a no no reading can turn measures (FA.3); a reading begun in the background
# answers a no, the quiet check or the queue, or is taken twice (FA.4); one is begun beside a figure, a claim or a pin, or
# holds its starter's output (FA.5); what the gate let in since the reading is not charged on top of it (FA.6).
fa_kept() { rm -rf "$D/m"; mkdir "$D/m"; : > "$D/n"; [ -z "${1:-}" ] || echo "$1 $((1100 - $2)) $((1100 - $2))" > "$D/m/busy"; }   # <cores> <age>
fa() {  # <commands> -> what a command of its own says, and how often it measured; r is the room question
  env -u BIONIC_PROBE_BUSY_CORES ${FA_ENV:-} PATH="$D/bin:$PATH" BIONIC_BUSY_DIR="$D/m" bash -c '. "$GATE_LIB"
    r() { gate_room | sed -E "s/room=([a-z]*) busy=([^ ]*).*/\2 \1/"; }
    begun() { _res_busy_begin; for i in {1..200}; do [ ! -s "$BIONIC_BUSY_DIR/busy" ] || break; sleep 0.05; done; }; '"$1" | paste -sd, - | tr '\n' '|'
  grep -c . "$D/n"
}
world_clock 1100
expect_eq "FA.1 a yes takes a kept figure of thirty seconds and measures nothing; at thirty-one it is measured" \
  "5 yes|0 4.00 yes|1" "$(fa_kept 5 30; fa r) $(fa_kept 5 31; fa r)"
expect_eq "FA.2 a no on a figure ten seconds old is measured afresh and answered by that; a command that asks twice and is told no measures once" \
  "4.00 yes|1 7.00 no,7.00 no|1" "$(fa_kept 9 10; fa r) $(fa_kept 9 10; fa 'echo x > "$BIONIC_BUSY_DIR/../n"; r; r' | awk -F'|' '{ print $1 "|" $2 - 1 }')"
expect_eq "FA.3 a no for the memory in use measures nothing" "9 no|0" "$(fa_kept 9 10; FA_ENV=BIONIC_PROBE_USED_PCT=90 fa r)"
expect_eq "FA.4 a reading begun in the background gives a yes; a no on it is measured once more, whoever asks again; the quiet check takes its own" \
  "4.00 yes,4.00 yes|1 10.00 no,10.00 no|3 7.0|2" "$(fa_kept; fa 'begun; r; r') $(fa_kept; echo x > "$D/n"; fa 'begun; r; r') $(fa_kept; fa 'begun; gate_idle; echo ${GATE_BUSY%% *}')"
FA_B='_res_busy_begin; echo ${!:-none}'
expect_eq "FA.5 none is begun beside a kept figure, a live claim or a pin, and one begun leaves its starter's output free" \
  "none|0 none|0 none|0 free|0" "$(fa_kept 5 10; fa "$FA_B") $(fa_kept; mkdir "$D/m/busy.lock"; echo $$ > "$D/m/busy.lock/pid"; fa "$FA_B"
  ) $(fa_kept; fa "BIONIC_PROBE_BUSY_CORES=1; $FA_B") $(fa_kept; fa 'x="$(_res_busy_begin)"; [ -s "$BIONIC_BUSY_DIR/busy" ] || echo free' | sed 's/|.*/|0/')"
fresh aged; world_machine 10 8192 30 0; gq_bin iostat "echo x >> '$D/n'"; world_clock 1090
bash -c '. "$GATE_LIB"; gate_place "$1" a T /p 2020 0 x' _ "$WORLD_SID" > /dev/null; plant 1 work k "$$"
printf 'admitted=1090\npromise=0:1.5:9\n' >> "$BIONIC_GATE_DIR/requests/1"; world_clock 1100; fa_kept 2 20
expect_eq "FA.6 on a figure twenty seconds old, a place given and a run let in ten seconds ago are charged in full, and nothing is measured" \
  "promised=3.11 held=2 free=2.89|0" "$(fa 'gate_room | cut -d" " -f4-6')"
D="$WORLD_ROOT/rows/one"; export BIONIC_GATE_DIR="$D/gate"
world_clock 1003
rm -r "$D/m"; gq_bin iostat "printf ' cpu\n us sy id\n 90 10  0\n  0  0100  9.00\n'"; OR_I="$(or_ask _res_busy_cores)"
gq_bin uname "echo Linux"; gq_bin sleep "[ \$1 != 2 ] || cp '$D'/then/* '$D'"; mkdir "$D/then"
or_was() { rm -rf "$D/m"; echo "cpu 100 0 100 800 0 0 0 0" > "$D/stat"; echo "100.00 1" > "$D/uptime"; echo "usage_usec 1000000" > "$D/cpu.stat"; }
echo "cpu 400 0 200 1300 100 0 0 0" > "$D/then/stat"; echo "102.50 1" > "$D/then/uptime"; echo "usage_usec 6000000" > "$D/then/cpu.stat"
echo "400000 100000" > "$D/cpu.max"; or_was; OR_L="$(or_ask _res_busy_cores)"; or_was
expect_eq "OR.3 an idle macOS whose columns touch, Linux by its ticks, and a processor quota by its own counter" \
  "0.00|4.00|2.00" "$OR_I|$OR_L|$(BIONIC_PROBE_CGROUP="$D" or_ask _res_busy_cores)"
or_left() {  # <pid> [old] -> the figure past a claim <pid> left, and what is left of the claim
  or_was; mkdir -p "$D/m/busy.lock"; echo "$1" > "$D/m/busy.lock/pid"; [ -z "${2:-}" ] || touch -t 202001010000 "$D/m/busy.lock"
  echo "$(or_ask _res_busy_cores) $(ls "$D/m")"
}
expect_eq "OR.4 the claim of a dead maker is taken over, and one a live maker has held past a minute; the reading alone is left" \
  "4.00 busy|4.00 busy" "$(or_left 99999999)|$(or_left $$ old)"
rm -r "$D/m"
expect_eq "OR.5 a pinned figure spans the two seconds to now, and nothing is kept" "3 1001 1003|no" \
  "$(BIONIC_BUSY_DIR="$D/m" BIONIC_PROBE_BUSY_CORES=3 _res_busy)|$([ -e "$D/m" ] && echo kept || echo no)"
or_late() { eval "or_claim() $(declare -f _slots_claim | sed 1d)"; _slots_claim() { echo "5 1003 1003" > "$D/m/busy"; or_claim "$@"; }; _res_busy_cores; }
or_lost() { _res_busy_measure() { echo 1 > "$D/m/busy.lock/pid"; echo "6 1003 1003" > "$D/m/busy"; echo 4; }; _res_busy_cores; }
OR_K="$(or_ask or_late)"; rm -r "$D/m"
expect_eq "OR.6 a figure kept between the look and the claim is read, and so is that of whoever took the claim over" \
  "5|6" "$OR_K|$(or_ask or_lost)"
rm -r "$D/m" "$D/n" "$D/bin/sleep"; gq_bin uname "echo Darwin"
gq_bin iostat "echo x >> '$D/n'; touch '$D/took'; sleep 1; printf ' cpu\n us sy id\n 90 10  0\n 30 10 60\n'"
or_slow() {  # an asker that finds the claim stale, and acts on it once the other has taken it over
  eval "or_old() $(declare -f _slots_old | sed 1d)"
  _slots_old() { or_old "$1" || return 1; touch "$D/saw"; wait_for 20 [ -e "$D/took" ]; }; _res_busy_cores
}
mkdir -p "$D/m/busy.lock"; echo $$ > "$D/m/busy.lock/pid"; touch -t 202001010000 "$D/m/busy.lock"
or_ask or_slow > "$D/a" & OR_A=$!; wait_for 20 [ -e "$D/saw" ]; or_ask _res_busy_cores > "$D/b"; wait "$OR_A"
expect_eq "OR.7 two askers meet one stale claim: one takes it over and measures, and the other reads its figure (a|b|measured)" \
  "4.00|4.00|1" "$(cat "$D/a")|$(cat "$D/b")|$(grep -c . "$D/n")"

# gq -> 0 no request running or waiting, 1 one is, 2 the lock or the store could not be had
gq() { ( . "$GATE_LIB" 2>/dev/null; l="$(gate_list)" || { printf 2; exit; }; case "$l" in *" waiting "*|*" admitted "*) printf 1 ;; *) printf 0 ;; esac ); }

# frozen_lock [old] — the store's lock held by a sleep with its pid and start, a holder alive that never touches it;
# `old` dates the lock 2020, past the one-minute bound on any hold. It is not sent a stop: the system loses one that
# lands between a process's fork and its exec.
frozen_lock() {
  local p
  sleep 300 & p=$!; BG="$BG $(own_pid "$p")"; FZ="$p"
  mkdir -p "$BIONIC_GATE_DIR/lock"
  printf '%s\n' "$(_slots_since "$p")" > "$BIONIC_GATE_DIR/lock/since"
  printf '%s\n' "$p" > "$BIONIC_GATE_DIR/lock/pid"
  [ "${1:-}" != old ] || touch -t 202001010000 "$BIONIC_GATE_DIR/lock"
}
lk_state() { ( . "$GATE_LIB" 2>/dev/null; _slots_state "$BIONIC_GATE_DIR/lock" ); }
lk_pid() { cat "$BIONIC_GATE_DIR/lock/pid" 2>/dev/null; }
# lk_tries <name> <n> — <name>.tries holds <n> lines or more; one not written yet holds none
lk_tries() { local c; c="$(grep -c . "$D/$1.tries" 2>/dev/null)"; [ "${c:-0}" -ge "$2" ]; }

section "§FROZEN-HOLDER — a lock held by a live process that does not move is taken over after its bound, and the waiters go on"
# fails-when: a live holder is never taken over, so a frozen holder past one minute answers every waiter 2 (FH.2) and
# an ask is never decided (FH.3); or one is taken over at once, so a lock held under the bound is lost (FH.1).
fresh frozen; world_machine 8 8192 30 1.0; world_cost k 30
frozen_lock
expect_eq "FH.0 the fixture: the planted lock's holder lives, and the lock reads live (state|holder lives)" \
  "live|yes" "$(lk_state)|$(kill -0 "$FZ" 2>/dev/null && echo yes)"
expect_eq "FH.1 a lock under the bound, its holder alive, is kept: the waiter's bound ends first (quiet rc|lock's pid)" \
  "2|$FZ" "$(BIONIC_GATE_LOCK_TRIES=5 gq 2>/dev/null)|$(lk_pid)"
touch -t 202001010000 "$BIONIC_GATE_DIR/lock"
expect_eq "FH.2 the same lock past the bound is taken over: the waiter is answered, the lock given back, its holder untouched (quiet rc|lock|holder lives)" \
  "0|none|yes" "$(BIONIC_GATE_LOCK_TRIES=5 gq 2>/dev/null)|$(test -d "$BIONIC_GATE_DIR/lock" && echo held || echo none)|$(kill -0 "$FZ" 2>/dev/null && echo yes)"
frozen_lock old
expect_eq "FH.3 an ask behind a frozen lock past the bound is decided (rc 0), and the lock given back" "0|none" \
  "$(BIONIC_GATE_LOCK_TRIES=5 ask_fg f1 work k 0)|$(test -d "$BIONIC_GATE_DIR/lock" && echo held || echo none)"
reap

section "§END-HELD — the end of a test keeps asking for the lock until it has it, and records ended"
# fails-when: gate_end gives up after some tries while a frozen holder keeps the lock, so the end is never recorded and
# the room stays held (EH.1, EH.2).
fresh end-held; world_machine 8 8192 30 1.0; world_cost k 30
plant 1 work k "$$"; printf 'admitted=1000\npromise=1:1:1\n' >> "$BIONIC_GATE_DIR/requests/1"
EH_B="$(gq)"
frozen_lock
# The ender counts its lock calls in end.tries.
BIONIC_GATE_LOCK_TRIES=2 bash -c '. "$1"; c="${2%.rc}.tries"; eval "_c_lock() $(declare -f _gate_lock | sed 1d)"
  _gate_lock() { echo lock >> "$c"; _c_lock; }
  gate_end 1 0 2> "$2.err"; echo "$?" > "$2.t"; mv "$2.t" "$2"' _ "$GATE_LIB" "$D/end.rc" &
BG="$BG $(own_pid $!)"
eh_calls() { lk_tries end 8 || has end.rc; }
wait_for 20 eh_calls
expect_eq "EH.0 the fixture: an admitted request reads busy, and its end asked behind a frozen lock under the bound (quiet rc|lock's pid)" \
  "1|$FZ" "$EH_B|$(lk_pid)"
expect_eq "EH.1 past six of the ender's lock calls, the end has not given up: still asking (eight calls or more|given up)" \
  "yes|no" "$(lk_tries end 8 && echo yes || echo no)|$(has end.rc && echo yes || echo no)"
touch -t 202001010000 "$BIONIC_GATE_DIR/lock"
wait_for 20 has end.rc
expect_eq "EH.2 the lock past its bound, the end has it: rc 0, ended recorded, and the queue reads quiet (rc|ended|quiet rc)" \
  "0|1000|0" "$(cat "$D/end.rc" 2>/dev/null)|$(field 1 ended)|$(gq)"
reap

section "§LOCK-FAIR — a waiter already behind for the lock is passed by few of the callers that ask after it"
# Each waiter asks while the lock is held and makes six tries; then fresh callers come one at a time: each asks, finds
# the lock held and frees it as it begins its first pause, so the waiter and that caller race for it. The winner holds
# it for the next. fails-when: a waiter behind pauses longer between tries than a fresh caller, so the callers that
# ask after it take the lock ahead of it again and again (LF.1).
fresh lock-fair
cat > "$WORLD_ROOT/lf-caller.sh" <<'LFC'
LF_D="$1"; LF_N="$2"; LF_R="$3"
. "$GATE_LIB" 2>/dev/null
sleep() {
  echo try >> "$LF_D/$LF_N.tries"
  [ "$LF_R" != fresh ] || [ -e "$LF_D/$LF_N.freed" ] || { : > "$LF_D/$LF_N.freed"; rm -rf "$_GD/lock"; }
  command sleep "$@"
}
_gate_store && _gate_lock || exit 1
echo "$LF_N" >> "$LF_D/order"
i=0; while [ "$i" -lt 1200 ]; do i=$((i + 1)); command sleep 0.05; done
LFC
lf_start() { bash "$WORLD_ROOT/lf-caller.sh" "$D" "$1" "$2" >/dev/null 2>&1 & LF_PID=$!; BG="$BG $(own_pid "$LF_PID")"; }
lf_more() { [ "$(grep -c . "$D/order" 2>/dev/null)" -gt "$1" ]; }
LF_B=6 LF_T=0 LF_P='' LF_C=0 LF_WON=''
lf_start s0 wait; wait_for 20 has order
for j in 1 2 3 4 5 6 7 8; do
  lf_start "w$j" wait; LF_W="$LF_PID"; wait_for 20 lk_tries "w$j" 6; p=0
  while [ "$LF_T" -le "$LF_B" ]; do
    LF_C=$((LF_C + 1)); n="$(grep -c . "$D/order")"; lf_start "c$LF_C" fresh; wait_for 20 lf_more "$n"
    [ "$(tail -n 1 "$D/order")" != "w$j" ] || { kill_tree "$LF_PID"; LF_WON="$LF_WON w$j"; break; }
    p=$((p + 1)) LF_T=$((LF_T + 1))
  done
  LF_P="$LF_P $p"
  [ "$LF_T" -le "$LF_B" ] || { kill_tree "$LF_W"; break; }
done
expect_eq "LF.0 the fixture: each fresh caller freed the held lock as it first paused, and the waiters that won took it in turn (frees|won in order|a caller came)" \
  "$LF_C|${LF_WON# }|yes" "$(ls "$D" | grep -c '^c[0-9]*\.freed$')|$(grep '^w' "$D/order" | tr '\n' ' ' | sed 's/ $//')|$([ "$LF_C" -ge 1 ] && echo yes)"
expect_eq "LF.1 eight waiters behind, met by fresh callers one at a time, all take the lock, passed at most $LF_B times in all (won|at most; passed each:$LF_P)" \
  "8|yes" "$(echo $LF_WON | wc -w | tr -d ' ')|$([ "$LF_T" -le "$LF_B" ] && echo yes || echo "no: $LF_T")"
reap

section "§SCAN-ALIVE — a scan asks once who is alive: one ps for every holder, and a dead or reused holder still reads gone"
# fails-when: the scan asks each request's holder alone, so twenty open requests start twenty ps (SA.1, SA.M); the one
# read takes a dead holder or a reused pid for the holder (SA.2).
fresh scan-alive; world_machine 8 8192 30 16
SA_PS="$D/ps-count"; mkdir -p "$SA_PS"
printf '#!/bin/sh\necho ps >> "%s/n"\nexec /bin/ps "$@"\n' "$SA_PS" > "$SA_PS/ps"; chmod +x "$SA_PS/ps"
i=0; while [ "$i" -lt 20 ]; do i=$((i + 1)); plant "$i" work k "$$"; done
sh -c 'exit 0' & SA_DEAD=$!; wait "$SA_DEAD"
plant 21 work k "$SA_DEAD"
printf 'key=k\nkind=work\nwho=%s:planted\ntree=%s\nasked=1000\nholder=%s:Thu Jan 1 00:00:00 1970\n' "$WORLD_SID" "$D" "$$" \
  > "$BIONIC_GATE_DIR/requests/22"
sa_scan() {  # <gate lib> -> "<ps started>|<waiting>|<the waiting ids>" of one scan under the lock
  ( . "$1" 2>/dev/null; _gate_store && _gate_lock || exit 1; : > "$SA_PS/n"; PATH="$SA_PS:$PATH"; _gate_scan; _gate_unlock
    printf '%s|%s|%s' "$(grep -c . "$SA_PS/n")" "$_G_WAIT" "$(printf '%s' "$_G_QUEUE" | awk 'NF { print $3 }' | sort -n | tr '\n' ' ')" )
}
SA_IDS="$(seq 1 20 | tr '\n' ' ')"
expect_eq "SA.0 the fixture: the ps on PATH counts each start, and the dead holder is dead (count|dead)" "1|yes" \
  "$(: > "$SA_PS/n"; PATH="$SA_PS:$PATH" ps -p $$ >/dev/null; grep -c . "$SA_PS/n")|$(dead "$SA_DEAD" && echo yes)"
SA_OUT="$(sa_scan "$GATE")"
expect_eq "SA.1 twenty-two open requests, one scan: at most two ps, the twenty live holders waiting (at most two|waiting)" \
  "yes|20" "$(awk -v n="${SA_OUT%%|*}" 'BEGIN { if (n >= 1 && n <= 2) print "yes" }')|$(printf '%s' "$SA_OUT" | cut -d'|' -f2)"
expect_eq "SA.2 the dead holder's request and the reused pid's are gone, the twenty live ones wait (the waiting ids)" \
  "$SA_IDS" "${SA_OUT##*|}"
MSA="$(mutant scan-alive)"
anchor file payload/scripts/lib/gate.sh 'if [ -n "${_G_SEEN:-}" ]; then'
sed -i.bak 's/if \[ -n "\${_G_SEEN:-}" \]; then/if false; then/' "$MSA"
SA_MUT="$(sa_scan "$MSA")"
expect_eq "SA.M the mutant asking each holder alone still scans alike, and starts more than two ps (more|waiting|ids)" \
  "yes|20|$SA_IDS" "$(awk -v n="${SA_MUT%%|*}" 'BEGIN { if (n > 2) print "yes" }')|${SA_MUT#*|}"
reap

section "§HELD — an open writer is held what landed tasks used on average over their life, until its first test is let in; from then on only its tests count (AC-28.4)"
# fails-when: a writer's promise outlives its first test, its landing or its stop, or ends before any of them; it is sized by the seconds
# tests ran, by a stopped agent's runs, by the room, by the old list or by nothing where an earlier run at this root landed a task; a
# small figure is raised or dropped; a start nobody can read, or a cost that cannot be kept, is not said or stops a landing.
hd_plan() { mkdir -p "$D/repo/.bionic/docs/plans/epic-x"; : > "$D/repo/.bionic/docs/plans/epic-x/$1.plan.md"; printf '%s' "$D/repo/.bionic/docs/plans/epic-x/$1.plan.md"; }
hd_run() {  # <id> <agent> <admitted or -> <ended or -> <cores> — a test run of the agent's, this shell its holder
  plant "$1" work k "$$"
  sed "s/^who=.*/who=$WORLD_SID:$2/" "$BIONIC_GATE_DIR/requests/$1" > "$D/r" && mv "$D/r" "$BIONIC_GATE_DIR/requests/$1"
  [ "$3" = - ] || printf 'admitted=%s\npromise=0:%s:60\n' "$3" "$5" >> "$BIONIC_GATE_DIR/requests/$1"
  [ "$4" = - ] || printf 'ended=%s\nrc=0\n' "$4" >> "$BIONIC_GATE_DIR/requests/$1"
}
hd_lib() { ( . "$REPO_ROOT/payload/scripts/lib/fill.sh" 2>/dev/null; "$@" 2>&1 ); }
HD_1000=1970-01-01T00:16:40Z   # the planted clock's start
hd_landed() { hd_lib gate_landed "$1" "$WORLD_SID:$2" "${3-$HD_1000}"; }
hd_kept() { cut -d' ' -f1-4 "$BIONIC_GATE_DIR/cost/agents" 2>/dev/null | tail -n 1; }
hd_owed() {  # <plan> <name>... -> the promises those open writers still hold, by their roster
  local p="$1"; shift
  ( . "$REPO_ROOT/payload/scripts/lib/fill.sh" 2>/dev/null; printf '%s\n' "$@" | fill_gate_owed "$p" "$D/roster" "$WORLD_SID" 2>&1 )
}
hd_room() { room --plan "$1" --owed "$(hd_owed "$@")"; }   # <plan> <name>...
hd_roster() { local n; for n in "$@"; do ( . "$REPO_ROOT/payload/scripts/lib/roster.sh"; roster_row_fixture session="$WORLD_SID" name="$n" launched_at=2026-09-02T00:00:00Z status=intended ); done > "$D/roster"; }
hd_land() { ( . "$REPO_ROOT/payload/scripts/lib/roster.sh"; roster_mark_landed "$D/roster" "$1" "$(printf '%040d' 1)" 2026-09-02T01:00:00Z ); }
fresh held; world_machine 8 8192 30 0; HP="$(hd_plan wave-1)"; HP2="$(hd_plan wave-2)"; hd_roster w1 w2 w3
expect_eq "HE.1 nothing landed at this root and no file measured: each writer is held one file's fixed figure, so of 6.4 cores a fourth finds no room (none open|one|two|three)" \
  "promised=0 room=yes|promised=$(pr 1) room=yes|promised=$(pr 2) room=yes|promised=$(pr 3) room=no" \
  "$(room --plan "$HP" --owed 0)|$(hd_room "$HP" w1)|$(hd_room "$HP" w1 w2)|$(hd_room "$HP" w1 w2 w3)"
printf '1 2.5 1.61\n' > "$BIONIC_GATE_DIR/factor"; HE_0="$(hd_room "$HP" w1)"; world_machine 8 8192 30 3.0
expect_eq "HE.1c …with files measured, the middle one's 2.5, whatever room is free (6.4 free|3.4)" \
  "promised=2.5 room=yes|promised=2.5 room=no" "$HE_0|$(hd_room "$HP" w1)"; world_machine 8 8192 30 0
hd_run 1 T9 1000 1060 6; printf '6 60 1000 T8 %s\n' "$HP" > "$BIONIC_GATE_DIR/cost/landed"
expect_eq "HE.1b …a stopped agent's runs are no measure of a task, nor is the list an earlier release kept" "promised=2.5 room=yes" "$(hd_room "$HP" w1)"
hd_run 2 T1 1000 1060 1; hd_run 3 T1 1030 1060 2; hd_run 4 T1 1200 1260 1.5; world_clock 1420; hd_landed "$HP" T1
expect_eq "HE.2 a task landed 420 s after it started, its runs at 1 and 2 cores together and then 1.5: 210 core-seconds over its life, so each open writer is held 0.5 (kept|one|two|three)" \
  "0.5 420 1420 T1|promised=0.5 room=yes|promised=1 room=yes|promised=1.5 room=yes" "$(hd_kept)|$(hd_room "$HP" w1)|$(hd_room "$HP" w1 w2)|$(hd_room "$HP" w1 w2 w3)"
HE_0=''; for n in '' yesterday 1970-01-01T00:23:40Z; do HE_0="$HE_0$(hd_landed "$HP" T1 "$n"; echo "$? ")"; done
expect_eq "HE.2b a start that is missing, unreadable or no earlier than the landing keeps nothing and says so (rc 1); an agent that ran no test keeps nothing (rc 0)" \
  "1 1 1 0|0.5 420 1420 T1" "$HE_0$(hd_landed "$HP" T7; echo $?)|$(hd_kept)"
expect_eq "HE.3 a later run at this root with nothing landed takes the earlier run's figure, and not a file's" \
  "promised=0.5 room=yes" "$(hd_room "$HP2" w1)"
hd_run 5 T2 1000 1060 7; hd_landed "$HP2" T2
expect_eq "HE.3b …and its own landed task's once one has landed; the earlier run keeps its own" "promised=1 room=yes|promised=0.5 room=yes" \
  "$(hd_room "$HP2" w1)|$(hd_room "$HP" w1)"
mkdir -p "$D/other/plans"; : > "$D/other/plans/wave-1.plan.md"
expect_eq "HE.3c …and another root takes neither" "promised=2.5 room=yes" "$(hd_room "$D/other/plans/wave-1.plan.md" w1)"
: > "$D/other/plans/small.plan.md"; hd_run 8 T5 1000 1010 1; world_clock 11000; hd_landed "$D/other/plans/small.plan.md" T5
expect_eq "HE.3d a task that used 10 core-seconds in 10,000 s counts for that little: not raised, not dropped" "promised=0.001 room=yes" "$(hd_room "$D/other/plans/small.plan.md" w1)"
hd_run 6 w1 - - 1
expect_eq "HE.4 hours on, w1's first test waits for its turn: its whole promise is held" "promised=1 room=yes" "$(hd_room "$HP2" w1)"
hd_run 6 w1 11000 - 3
expect_eq "HE.4b let in at 3 cores, in no reading yet: those 3 count, and for w1 nothing beside them" "promised=3 room=yes" "$(hd_room "$HP2" w1)"
world_clock 11005; HE_0="$(hd_room "$HP2" w1)"; hd_run 6 w1 11000 11060 3; world_clock 14600
expect_eq "HE.4c …nothing once a reading shows that run, nor when it has ended, nor with a second one waiting; w2 beside it, with no run yet, is held its 1 (running|ended|waiting|w2 too)" \
  "promised=0 room=yes|promised=0 room=yes|promised=0 room=yes|promised=1 room=yes" "$HE_0|$(hd_room "$HP2" w1)|$(hd_run 9 w1 - - 1; hd_room "$HP2" w1)|$(hd_room "$HP2" w1 w2)"
hd_land w2
expect_eq "HE.5 landed: w2 is owed nothing, and w3 beside it is owed its 1" "promised=0 room=yes|promised=1 room=yes" "$(hd_room "$HP2" w2)|$(hd_room "$HP2" w2 w3)"
hd_slots() { hd_lib roster_slot_writers "$D/roster" "$D/none" "$WORLD_SID" "$D/none" "${1:-}" | paste -sd' ' -; }
expect_eq "HE.5b stopped: w2 is no writer at work, so it is owed nothing" "w1 w2 w3|w1 w3" "$(hd_slots)|$(hd_slots "w2 2026-09-02T02:00:00Z")"
chmod 555 "$BIONIC_GATE_DIR/cost"; hd_run 7 T3 14000 14200 9
expect_eq "HE.6 a cost that cannot be kept is said (rc 1), and the figures kept stand" "1|promised=1 room=yes" \
  "$(hd_landed "$HP2" T3 >/dev/null; echo $?)|$(hd_room "$HP2" w3)"
hd_mark() {  # [<field>=<value>]... -> T3's roster mark at its landing: rc, the name marked, what it says; the fields make a second row; HD_FROM, the session that handed it on
  ( . "$REPO_ROOT/payload/scripts/lib/line.sh" 2>/dev/null; bionic_need roster.sh roster_path; LINE_SID="$WORLD_SID"
    mkdir -p "$D/repo/.bionic/tmp"; HD_R="$(roster_path "$D/repo" "$WORLD_SID")"
    if [ -n "${HD_FROM:-}" ]; then _line_plan_agent() { echo T3; }; roster_row_fixture session="$WORLD_SID" name=T3 row=T3 agent_id=a3 status=identified launched_at=1970-01-01T03:58:20Z adopted_from="$HD_FROM"
    else roster_row_fixture session="$WORLD_SID" name=T3 row=T3 agent_id=a3 status=intended launched_at=1970-01-01T03:53:20Z; fi > "$HD_R"
    [ "$#" -eq 0 ] || roster_row_fixture session="$WORLD_SID" name=T3 row=T3 agent_id=a3 status=intended "$@" >> "$HD_R"
    _line_roster_mark "$HP2" "$D/repo" T3 "$(printf '%040d' 2)" 2026-09-02T01:00:00Z > "$D/said" 2>&1; echo "$?|$LINE_MARKED|$(cat "$D/said")" )
}
expect_regex "HE.6b …the landing goes on: the roster is marked, and it says the cost was not kept" '^0\|T3\|.*T3.*not kept' "$(hd_mark)"
chmod 755 "$BIONIC_GATE_DIR/cost"
expect_eq "HE.6c …and the same landing with the folder writable says nothing and keeps it from the start its row names, 600 s back: 1,800 core-seconds, so 3, and with the 1 before it 2" \
  "0|T3||3 600 14600 T3|promised=2 room=yes" "$(hd_mark)|$(hd_kept)|$(hd_room "$HP2" w3)"
expect_eq "HE.6d …a row opened again 100 s back does not shorten the life" "0|T3||3 600 14600 T3" \
  "$(hd_mark launched_at=1970-01-01T04:01:40Z "extended=1970-01-01T04:01:40Z more")|$(hd_kept)"
expect_eq "HE.6e …and a row an earlier session handed on, with no launch of its own here, its name the plan's, gives the start it carries" "0|T3||6 300 14600 T3" \
  "$(HD_FROM=other hd_mark)|$(hd_kept)"
# An 8-core machine at the share and reserve a fresh install has, then one of 14: what each leaves free is worked out beside it.
HD_SET="$(cat "$CLAUDE_CONFIG_DIR/bionic/reserve")"; fresh held-scenes; printf '92\n' > "$CLAUDE_CONFIG_DIR/bionic/share"; printf '1\n' > "$CLAUDE_CONFIG_DIR/bionic/reserve"
HP="$(hd_plan wave-1)"; hd_roster w1 w2 w3 w4; landed_cost 0.7 "$HP"
hd_run 1 w1 1000 1050 2; hd_run 2 w1 1050 - 2; world_clock 1100
expect_eq "HE.7 one agent past its first test, 5.65 of 8 cores in use, 0.71 free: its reservation is not laid on the reading that holds its tests, so a second starts; on 14 cores with 11.17 in use, the same" \
  "promised=0 room=yes|promised=0 room=yes" "$(world_machine 8 8192 30 5.65; hd_room "$HP" w1)|$(world_machine 14 8192 30 11.17; hd_room "$HP" w1)"
expect_eq "HE.7b …an agent that has run none counts at what landed tasks used, 0.7, and none starts beside it (8 cores|14)" \
  "promised=0.7 room=no|promised=0.7 room=no" "$(world_machine 8 8192 30 5.65; hd_room "$HP" w4)|$(world_machine 14 8192 30 11.17; hd_room "$HP" w4)"
rm "$BIONIC_GATE_DIR"/cost/*; landed_cost 2.26 "$HP"; hd_run 3 w2 1000 1050 2; hd_run 4 w3 1050 - 2
expect_eq "HE.7c three agents past their first test, the processor 61% idle, a task using 2.26: a fourth starts; on 14 cores with 4.76 in use beside two, a third (8 cores|14)" \
  "promised=0 room=yes|promised=0 room=yes" "$(world_machine 8 8192 30 3.12; hd_room "$HP" w1 w2 w3)|$(world_machine 14 8192 30 4.76; hd_room "$HP" w1 w2)"
printf '%s\n' "$HD_SET" > "$CLAUDE_CONFIG_DIR/bionic/reserve"
R="$BIONIC_GATE_DIR/requests"; rm "$R"/* "$BIONIC_GATE_DIR"/cost/*; world_clock 1000; hd_run 1 w___ 1000 1060 2; hd_run 2 w___ 1000 - 9; world_clock 1060
NM="$(export LC_ALL=en_US.UTF-8 BIONIC_GATE_AGENT='w é'; . "$GATE"; hd_landed "$HP" 'w é'; cut -d' ' -f4 "$BIONIC_GATE_DIR/cost/agents"
  gate_owed "$WORLD_SID:w é"; BIONIC_GATE_MARK="$(gate_mark_put 'w é')" gate_mark_held; echo " $?"
  rm "$R"/*; gate_ask work k --within 0 >/dev/null; sed -n s/^who=//p "$R"/*)"
expect_eq "NM.1 one name" "w___ 0 0 $WORLD_SID:w___" "$(echo $NM)"
reap

section "§FREE-CORES — a file, an agent and a landing go in when the free cores cover them: the machine's, less those in use, those promised and not in use yet, and those held back (AC-28.1, AC-28.3, AC-28.5)"
# fails-when: the sum reads the load average (FC.1); a promise is dropped before a reading shows it, or kept after (FC.2);
# only promises are summed, so a program nobody asked for is not seen (FC.3); a setting other than share and reserve is
# read (FC.4); an unread figure lets work in beside other work, or stops the first (FC.5); what a request is expected to
# use is not written as it enters (FC.6); the cores held back are read from anywhere but `hold`, or the figure with
# nothing of ours is taken while ours runs or just after (FC.7).
fc_share() { printf '%s\n' "$1" > "$CLAUDE_CONFIG_DIR/bionic/share"; printf '%s\n' "$2" > "$CLAUDE_CONFIG_DIR/bionic/reserve"; }
fc_four() { state | sed -E 's/.* (busy=.*)/\1/'; }
fc_hold() { cat "$BIONIC_GATE_DIR/hold"; }
# FC.1 measures, as a pinned figure would stand in for the load too.
fresh fc1; fc_share 92 1; world_machine 14 8192 30 9; HOLD=1 ask_bg f0 work k 0; wait_for 20 has f0.rc; world_tick 60
gq_bin uname "echo Darwin"; gq_bin iostat "printf ' cpu\n us sy id\n 90 10  0\n 64  0 36\n'"
fc_real() { ( unset BIONIC_PROBE_BUSY_CORES; export BIONIC_PROBE_LOAD_1M=28 BIONIC_BUSY_DIR="$D/m" PATH="$D/bin:$PATH"; "$@" ); }
FC_R="$(fc_real room)"; fc_real ask_fg f1a work k 0 > "$D/f1a"
expect_eq "FC.1 the load at 28 and 9 of 14 cores in use, a file running: an agent and a file both go in (running|agent|file|cores in use)" \
  "0|promised=0 room=yes|0|8.96" "$(rc_of f0)|$FC_R|$(tail -n 1 "$D/f1a")|$(field "$(id_of f1a)" load)"
world_tick 60; HOLD=1 ask_bg f1 work k 0; wait_for 20 has f1.rc
FC_4="$(fc_four)"; world_tick 4; FC_4="$FC_4 $(ask_fg f2 work k 0)"; world_tick 1
expect_eq "FC.2 that file's $PROMISE is taken off until a reading that began three seconds after it was let in: another waits at four seconds, and at five goes in" \
  "busy=9 promised=$(pr 1) held=2.12 free=$(awk -v p="$PROMISE" 'BEGIN { printf "%g", 2.88 - p }') 75|busy=9 promised=0 held=2.12 free=2.88 0" "$FC_4|$(fc_four) $(ask_fg f3 work k 0)"
fresh fc3; fc_share 80 0; world_machine 8 8192 30 0; busy 2.0; export BUSY_FILE="$D/busy"
HOLD=1 ask_bg o1 work k 0; wait_for 20 has o1.rc; world_tick 60; FC_N="$(nreq)"; FC_R="$(room)"; busy 6.0
ask_bg o2 work k 99999; wait_for 20 asked_by o2; world_tick 1; wait_for 20 looked o2; FC_3="$(room) $(rc_of o2) $(($(nreq) - FC_N))"
busy 2.0; world_tick 1; wait_for 20 has o2.rc; unset BUSY_FILE
expect_eq "FC.3 four more cores in use that no request asked for: there is no room for an agent, and a file waits until they are free again (before|during, the asks filed since|after)" \
  "promised=0 room=yes|promised=0 room=no none 1|0" "$FC_R|$FC_3|$(rc_of o2)"
fresh fc4; world_machine 14 8192 30 0; fc_share 92 1; FC_4="$(st_f held)"; printf '99 900 5\n' > "$BIONIC_GATE_DIR/line"; printf '30\n9.0\n' > "$BIONIC_GATE_DIR/idle"
FC_4="$FC_4 $(st_f held) $(st_f free)"; fc_share 50 2
expect_eq "FC.4 the share and the reserve alone set what is held back; the store of an earlier release changes nothing (settings read|held at 92 and 1, with that store, free|held at 50 and 2)" \
  "bionic/gate bionic/reserve bionic/share|2.12 2.12 11.88|9" "$(/usr/bin/grep -oE '\}/bionic/[a-z]+' "$GATE" | cut -c3- | sort -u | paste -sd' ' -)|$FC_4|$(st_f held)"
fresh fc5; fc_share 80 0; world_machine 8 8192 30 0; busy -; export BUSY_FILE="$D/busy"; FC_R="$(room)"
HOLD=1 ask_bg q1 work k 0; wait_for 20 has q1.rc; world_tick 60
expect_eq "FC.5 the cores in use unreadable: with nothing running a file goes in and an agent has room; beside it neither does (room|file|room|file)" \
  "promised=0 room=yes|0|promised=0 room=no|75" "$FC_R|$(rc_of q1)|$(room | sed 's/promised=[^ ]*/promised=0/')|$(ask_fg q2 work k 0)"
unset BUSY_FILE
fresh fc6; world_machine 8 8192 85 0; mkdir -p "$D/tests"; echo x > "$D/tests/v.test.sh"
FC_K="$(costf v.test.sh "$D")"; mkdir -p "${FC_K%/*}"; printf '50:990:1:2.0:%s:44:990\n' "$(git hash-object "$D/tests/v.test.sh")" > "$FC_K"
( cd "$D" && ask_fg v1 work v.test.sh 0 && CLASS=browser ask_fg v2 work pw 0 && ask_fg v3 whole tests/run.sh 0 ) >/dev/null
echo y > "$D/tests/v.test.sh"; ( cd "$D" && ask_fg v4 work v.test.sh 0 ) >/dev/null
expect_eq "FC.6 a request says as it enters what it is expected to use, let in or not: its cores, its seconds and its version's record; one that takes all the room says none (file|browser|whole|a new version)" \
  "2.0:50:44|-:0:0|-:0:0|2.0:50:0" "$(for i in v1 v2 v3 v4; do field "$(req_of "$i")" want; done | paste -sd'|' -)"
fresh fc7; world_machine 8 8192 30 1.0; PLANT_CPU=0:1 HOLD=1 ask_bg h1 work k 0; wait_for 20 has h1.rc; FC_H="$(fc_hold)"; world_tick 60; world_machine 8 8192 30 3.0
ask_fg h2 work k 0 >/dev/null; FC_H="$FC_H|$(fc_hold)"; release h1; ask_fg h3 work k 0 >/dev/null; FC_H="$FC_H|$(fc_hold)"
world_tick 60; state >/dev/null; world_tick 60; ask_fg h4 work k 0 >/dev/null; FC_H="$FC_H|$(fc_hold)"
printf '5 900 1.0\n' > "$BIONIC_GATE_DIR/hold"; FC_H="$FC_H|$(st_f held)"; printf 'x -3 y\n' > "$BIONIC_GATE_DIR/hold"
expect_eq "FC.7 hold keeps the cores held back, 0 while nothing has moved them, and those in use with nothing of ours: not taken beside a run, nor in a reading a run ended in; one that was moved is read as it stands, and one nobody can read is the start (alone|beside|just ended|later|moved|unreadable)" \
  "1.6 0 1.0|1.6 0 1.0|1.6 0 1.0|1.6 0 3.0|5|1.6" "$FC_H|$(st_f held)"
reap

section "§NEW-FOLDER — a file with no record in this folder is promised what it measured in another, and an ended program's request is closed"
# fails-when: a file new to a folder is counted at the fixed figure (OF); an ended program's request stays open, or is ended
# before it can be handed back (DR).
ll_in() { ( . "$GATE_LIB" 2>/dev/null; _gate_store || exit 1; "$@" 2>&1 ); }
fresh of; world_machine 8 8192 30 0; mkdir -p "$BIONIC_GATE_DIR/cost"
printf '70:900:1:0.9:x\n' > "$BIONIC_GATE_DIR/cost/0123abcd%f.test.sh"; touch -t 202001010000 "$BIONIC_GATE_DIR/cost/0123abcd%f.test.sh"
printf '70:900:1:4:x\n' > "$BIONIC_GATE_DIR/cost/0123abcd%sub%g.test.sh"
OF_1="$(want f.test.sh)"; printf '80:950:1:0.7:x\n' > "$BIONIC_GATE_DIR/cost/4567abcd%f.test.sh"
expect_eq "OF.1 a file with no record here is promised what it measured in the folder that ran it last (one folder|two)" \
  "0.9:70:0|0.7:80:0" "$OF_1|$(want f.test.sh)"
expect_eq "OF.2 one run nowhere gets the fixed figure, though a path that ends in its name is kept" "$PROMISE:0:0" "$(want g.test.sh)"
expect_eq "OF.3 a browser run of that name is no such file: it is promised the room" "-:0:0" "$(want f.test.sh "$D" work browser)"
world_cost_cores f.test.sh 30 2.5; expect_eq "OF.4 its own record, once it has one, is the one read" "2.5:30:0" "$(want f.test.sh)"

fresh dr; world_machine 8 8192 30 8; bash -c : & DR_PID=$!; wait "$DR_PID"
plant 1 work k "$$"; plant 2 work k "$DR_PID"; plant 3 work k "$DR_PID"; printf 'admitted=1000\npromise=0:1:9\n' >> "$BIONIC_GATE_DIR/requests/3"
plant 4 work k "$DR_PID"; state >/dev/null; DR_0="$(field 2 ended)$(field 4 ended)"; ll_in _gate_holder 4 -; world_tick 60
expect_match "DR.1 a minute on, a request that waited or ran for an ended program is in neither count; a live one is" \
  "* admitted=0 waiting=1 *" "$(state)"
expect_eq "DR.2 …both are written ended; one handed back within the minute keeps its turn (at first|waiting|running|handed back)" \
  "|gone 1060|137 1000| " "$DR_0|$(field 2 rc) $(field 2 ended)|$(field 3 rc) $(field 3 ended)|$(field 4 rc) $(field 4 ended)"
reap

section "§ROOM-FOLLOWS-QUEUE — a second writer starts only while tests wait less than they run, and a lone one always starts (AC-33.3)"
# fails-when: a writer finds room behind a queue that is backing up, or the refusal gives no figure (RQ.1, RQ.3); one is refused
# with the wait the smaller, or for an ended program's wait (RQ.1); a lone writer is refused (RQ.2).
rq_room() { ll_in gate_room --plan "$RQ_PLAN" --owed 1 | sed -E 's/ busy=.* waiting=/ waiting=/'; }
fresh rq; world_machine 8 8192 30 1.0; mkdir -p "$D/plans"; RQ_PLAN="$D/plans/p.plan.md"; : > "$RQ_PLAN"; landed_cost 1 "$RQ_PLAN"
plant 1 work k "$$"; printf 'admitted=1000\npromise=0:1:60\n' >> "$BIONIC_GATE_DIR/requests/1"; world_tick 100; plant 2 work k "$$"
world_tick 50; plant 3 work k "$$"; plant 4 work k "$DR_PID"; RQ_0="$(rq_room)"; world_tick 60; RQ_1="$(rq_room)"
expect_eq "RQ.1 one test has run 150 s and two have waited 50 s in all: a second writer has room; at 210 s against 170 s, still; once they have waited longer than it ran, none" \
  "room=yes waiting=2 waited=50 ran=150|room=yes waiting=2 waited=170 ran=210|room=no waiting=2 waited=410 ran=330" "$RQ_0|$RQ_1|$(world_tick 120; rq_room)"
rq_fill() { ( . "$REPO_ROOT/payload/scripts/lib/fill.sh" 2>/dev/null; . "$REPO_ROOT/payload/scripts/lib/follow.sh" 2>/dev/null
  RQ_WORK="$1"; shift; follow_rows() { FOLLOW_WRITERS="$RQ_WORK"; }; follow_places() { return 1; }; fill_ledger_live() { :; }; roster_slot_writers() { printf '%s' "$RQ_WORK"; }
  [ "$1" != fill_gate_width ] || fill_facts_load "$RQ_PLAN"; "$@" ); }  # the width's callers load the run's facts first
rq_start() { if fill_start_free "$RQ_PLAN" T2 "$D/roster" "$WORLD_SID" "$D/none"; then echo starts; else echo "$FILL_WHY: $FILL_SAID"; fi; }
expect_eq "RQ.2 the same queue: with no agent at work the first writer is offered and starts; beside one, neither (offered|starts)" "1|starts 1|room" \
  "$(rq_fill '' fill_gate_width 0 0 1)|$(rq_fill '' rq_start) $(rq_fill T1 fill_gate_width 1 1 1)|$(rq_fill T1 rq_start | sed 's/:.*//')"
expect_contains "RQ.3 …and the refusal says both figures" "tests in line have waited 410 s, those running have run 330 s" "$(rq_fill T1 rq_start)"
expect_contains "RQ.3b …and the four the free cores are made of" \
  "1.0 of 8 cores are in use, 1 promised to what is open and does not show yet, 1.6 held back and 4.4 free, where it needs 1;" "$(rq_fill T1 rq_start)"
reap

finish
