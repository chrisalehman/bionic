#!/bin/bash
# tools/speed.sh — the timing protocol, on a run the generator writes
#     bash tools/speed.sh build [<rows>] [<lines>] [<commit>]   the copies built under SPEED_DIR (default: a new scratch folder)
#     bash tools/speed.sh time <command> [<runs>]     one command timed on its copy, the middle of <runs> (default 3)
#     bash tools/speed.sh count <command>             the programs one run of it starts (sp_traced)
#     bash tools/speed.sh watch <program> [<args>]    any other command, run until a quiet run, twice at most: its print and exit
# Commands (sp_cmd): resume, card, tick, check, sitrep, close on the plain copy; watch-cold, watch-kept on the pr copy;
# ready on the ready copy (a run that prints neither a `waiting:` line nor QUEUED did not stop before the suites: void).
# Hooks with a registered limit are fed on the plain copy the payload the host hands them (sp_hook).
# The dispatch wall runs on the dispatch copy, set up as the ready one and snapped before its launch.
# A hook runs under the shell its first line names (SPEED_HOOK_SHELL names another), timed and counted under it. `time` counts
# nothing and prints that shell; `count` prints it, `loaded=` (every byte taken in, the hold's facts file with the log's reads)
# and `log_read=` (the log's reads alone). A bash from 4.1 on is traced by xtrace, an older one by a BASH_ENV DEBUG trap.
# `time` and `count` read the copies at SPEED_DIR (sp_copies), else the folder the last `build` under this TMPDIR named. `build` clones
# <commit>, or HEAD (sharing objects), and writes in it the run of tests/lib/fixture-run.sh, <rows> rows (100), about <lines> lines (5850): the plain
# copy, the pr copy (adds a pull request, an origin whose main is the run's base, a stand-in `gh` answering OPEN), the ready copy
# (sp_ready_setup's) and the dispatch copy. No verb runs against the live project. Every run has CLAUDE_PROJECT_DIR,
# CLAUDE_PLUGIN_ROOT and CLAUDE_PLUGIN_DATA unset, a TMPDIR, home, gate store and config folder of the copy's own, and starts from
# the snapshot (sp_snap), one at a time. The processor is read before, through and after each run (lib/gate.sh gate_watch), and one
# reading over what a quiet machine may use besides the run makes it void, whatever its time. Each run appends a line to
# <copy>/out/timings.log; a valid one is printed and keeps its print in <copy>/out/<label>.out and .err. A void run is run again under
# its label, 2 x <runs> tries at most. <runs> valid runs end in a `median` line with the least of them, the void ones counted; too few,
# with the machine busy in one, in `not measured: <command>: <what ran>` and exit 75. SPEED_WITHIN=<s> ends the runs at the first
# valid one at or under <s> seconds: the least can only fall, so a verdict on it is already given.
# EXITS. 0 done; 1 a step failed (named on stderr); 64 a usage fault; 75 not measured.

set -u
if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "${BASH_VERSINFO[0]}" -lt 5 ] && [ -x /opt/homebrew/bin/bash ]; then exec /opt/homebrew/bin/bash "$0" "$@"; fi
SP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SP_BASH="${SPEED_BASH:-/opt/homebrew/bin/bash}"; [ -x "$SP_BASH" ] || SP_BASH="$(command -v bash)"
SP_SID=f1x7c0de-0000-4000-8000-00000000a001
SP_PLAN_REL=.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md
SP_REC_REL=.bionic/docs/record/wave-01-fx
. "$SP_ROOT/tests/lib/fixture-run.sh"
. "$SP_ROOT/payload/scripts/lib/gate.sh"

sp_die() { echo "speed.sh: $*" >&2; exit 1; }

sp_env() {
  local d="$1"; shift
  ( cd "$d/proj" && exec env -u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR \
      -u BIONIC_HOOKS_DIR PATH="$d/bin:$(dirname "$SP_BASH"):$PATH" TMPDIR="$d/tmpdir/" HOME="$d/home" CLAUDE_CODE_SESSION_ID="$SP_SID" \
      CLAUDE_CONFIG_DIR="$d/config" BIONIC_GATE_DIR="$d/gate" "$@" )
}

sp_log() { ( . "$1/proj/payload/scripts/lib/log.sh" && log_home "$1/proj/$SP_PLAN_REL" ) 2>/dev/null; }  # <copy> -> the run's log, in its home

sp_snap() {
  local d="$1" p="$1/proj"
  rm -rf "$d/snap" && mkdir -p "$d/snap/handoffs" || return 1
  cp -R "$p/$SP_REC_REL" "$d/snap/rec" && cp -R "$p/.bionic/tmp" "$d/snap/tmp" && cp "$p/$SP_PLAN_REL" "$d/snap/plan" || return 1
  [ ! -d "$p/.bionic/docs/record/handoffs" ] || cp -R "$p/.bionic/docs/record/handoffs/." "$d/snap/handoffs/" || return 1
  [ ! -d "$p/.git/bionic-seal" ] || cp -R "$p/.git/bionic-seal" "$d/snap/seal"
}
sp_restore() {
  local d="$1" p="$1/proj" t
  sp_settle "$d" || return 1
  for t in "$p"/.bionic/tmp/landing/*; do [ ! -e "$t" ] || git -C "$p" worktree remove --force "$t" >/dev/null 2>&1; done
  rm -rf "$p/$SP_REC_REL" "$p/.bionic/docs/record/handoffs" "$p/.bionic/tmp" "$p/.git/bionic-seal"
  git -C "$p" worktree prune
  cp -R "$d/snap/rec" "$p/$SP_REC_REL" && cp -R "$d/snap/tmp" "$p/.bionic/tmp" && cp "$d/snap/plan" "$p/$SP_PLAN_REL" || return 1
  if [ -n "$(ls -A "$d/snap/handoffs" 2>/dev/null)" ]; then
    mkdir -p "$p/.bionic/docs/record/handoffs" && cp -R "$d/snap/handoffs/." "$p/.bionic/docs/record/handoffs/" || return 1
  fi
  [ ! -d "$d/snap/seal" ] || cp -R "$d/snap/seal" "$p/.git/bionic-seal"
  [ ! -f "$d/snap/tree-head" ] || git -C "$d/tree" reset -q --hard "$(cat "$d/snap/tree-head")"
  rm -rf "$d/tmpdir" "$d/gate" "$d/home" && mkdir -p "$d/tmpdir" "$d/gate" "$d/home"
}

# sp_settle <copy> -> 0 once no process runs the copy's code, as the check a ready run detaches, so the snapshot is put back
# under no live writer; 1 when one still runs SPEED_SETTLE seconds (300) on, each named on stderr. It ends nothing.
sp_settle() {
  local n=0
  while pgrep -f "$1/proj/" > /dev/null; do
    [ "$n" -lt "$(( ${SPEED_SETTLE:-300} * 5 ))" ] || { pgrep -lf "$1/proj/" | sed 's/^/speed.sh: still running: /' >&2; return 1; }
    sleep 0.2; n=$((n + 1))
  done
}

sp_bind() {
  printf 'plan=none\nengaged_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$1/proj/.bionic/tmp/engaged-$SP_SID.state"
  sp_env "$1" "$SP_BASH" hooks/session-poker.sh bind "$1/proj/$SP_PLAN_REL" > "$1/out/bind.out" 2>&1 || sp_die "the bind of $1 failed: $(tail -1 "$1/out/bind.out")"
  printf 'cwd=%s\n' "$1/proj" > "$1/proj/.bionic/tmp/loaded-$SP_SID.state"
}

sp_build() {
  local rows="${1:-100}" lines="${2:-5850}" d p pl row at
  at="$(git -C "$SP_ROOT" rev-parse --verify -q "${3:-HEAD}^{commit}")" || sp_die "no commit '${3:-HEAD}' in $SP_ROOT"
  d="${SPEED_DIR:-}"; [ -n "$d" ] || d="$(mktemp -d "${TMPDIR:-/tmp}/speed.XXXXXX")" || sp_die "no scratch folder"
  mkdir -p "$d" && d="$(cd "$d" && pwd -P)" || sp_die "no folder $d"
  rm -rf "$d/plain" "$d/pr" "$d/ready" "$d/dispatch"; mkdir -p "$d/plain/out" "$d/plain/tmpdir" "$d/plain/gate" "$d/plain/config" "$d/plain/bin"
  git -c advice.detachedHead=false clone -q --shared "$SP_ROOT" "$d/plain/proj" && git -C "$d/plain/proj" checkout -q -B main "$at" \
    || sp_die "no checkout of $SP_ROOT"
  p="$d/plain/proj"
  FIXTURE_LIB="$p/payload/scripts/lib" FIXTURE_JOBS="${FIXTURE_JOBS:-16}" fixture_run "$p" "$rows" "$lines" 8 > "$d/plain/out/fixture.out" 2>&1 \
    || sp_die "the fixture was not built: $(tail -1 "$d/plain/out/fixture.out")"
  cp -R "$d/plain" "$d/pr" && cp -R "$d/plain" "$d/ready" && cp -R "$d/plain" "$d/dispatch" || sp_die "the copies were not made"
  sp_bind "$d/plain"
  printf 'Summary\n- A timing copy of a generated run, written so that resume has a handoff to read.\nGoal\n- Time resume.\nState\n- Nothing here is real work.\nNext\n- Resume the copy.\n' \
    | sp_env "$d/plain" "$SP_BASH" hooks/session-poker.sh handoff 'timing copy' > "$d/plain/out/handoff.out" 2>&1 || sp_die "no handoff was written"
  sp_env "$d/plain" "$SP_BASH" payload/scripts/reader.sh "$d/plain/proj/$SP_PLAN_REL" step > "$d/plain/out/step.out" 2>&1 \
    || sp_die "the run's step was not read after the handoff: $(tail -1 "$d/plain/out/step.out")"
  sp_snap "$d/plain" || sp_die "no snapshot of the plain copy"
  pl="$d/pr/proj/$SP_PLAN_REL"
  ( . "$d/pr/proj/payload/scripts/lib/line.sh" && . "$d/pr/proj/payload/scripts/lib/log.sh" \
    && line_published_event "$pl" part=pr url=https://example.invalid/pull/1 branch=wave/01-fx "commit=$(git -C "$d/pr/proj" rev-parse wave/01-fx)" base=main by=publish ) \
    || sp_die "the request was not recorded"
  FIXTURE_LIB="$d/pr/proj/payload/scripts/lib" _fx_seal "$d/pr/proj/payload/scripts/lib" "$pl" "$d/pr/proj/$SP_REC_REL/run.log"
  # A clone's remote refs are its source's: fetched from the copy's own origin, a pass's merge look moves none of the refs its
  # token hashes, so the next pass is kept.
  git init -q --bare "$d/pr/origin.git" && git -C "$d/pr/proj" push -q "$d/pr/origin.git" "$(git -C "$d/pr/proj" rev-parse main):refs/heads/main" \
    && git -C "$d/pr/proj" remote set-url origin "$d/pr/origin.git" && git -C "$d/pr/proj" fetch -q origin || sp_die "no origin for the pr copy"
  printf '#!/bin/sh\nprintf "OPEN -\\n"\n' > "$d/pr/bin/gh"; chmod +x "$d/pr/bin/gh"
  sp_bind "$d/pr"; sp_snap "$d/pr" || sp_die "no snapshot of the pr copy"
  sp_ready_setup "$d/ready" && sp_ready_setup "$d/dispatch" dispatch || sp_die "a ready copy was not set up"
  printf '%s\n' "$d" 2>/dev/null > "${TMPDIR:-/tmp}/bionic-speed-last" || :
  echo "built: $d"
  for row in plain pr ready dispatch; do
    echo "$row: log $(awk 'END { print NR }' "$(sp_log "$d/$row")") lines, $(wc -c < "$(sp_log "$d/$row")" | tr -d ' ') bytes; plan $(cksum < "$d/$row/proj/$SP_PLAN_REL")"
  done
}

sp_ready_setup() {
  local d="$1" p="$1/proj" pl="$1/proj/$SP_PLAN_REL" l="$(sp_log "$1")" cut last n ti
  cut="$(awk '/^run\/v1\|ev=ask\|key=approve:release\|/ { print NR - 1; exit }' "$l")"
  [ -n "$cut" ] && head -n "$cut" "$l" > "$l.cut" && mv "$l.cut" "$l" || return 1
  n="$(awk '/^\| T[0-9]+ \|/ { n++ } END { print n + 1 }' "$pl")"
  last="$(awk '/^## Tasks/ { t = 1; next } t && /^## / { exit } t && /^\| T[0-9]+ / { k = NR } END { print k }' "$pl")"
  awk -v k="$last" -v r="| T$n | 7 | build | The timing row. One line of README.md changes, so a writer has a tree to land; no work of the run. complexity: standard | — | 15 | REQ-1 | README.md, tests/shell-lint.test.sh, .bionic/docs/record/wave-01-fx/T$n.md | record/wave-01-fx/T$n.md |" \
    '{ print } NR == k { print r }' "$pl" > "$pl.new" && mv "$pl.new" "$pl" || return 1
  printf '\n## T%s — The timing row\n\nA fixture of the timing copy: the writer changes one line of README.md and lands it.\n' "$n" >> "$pl"
  plan_fixture_reuse "$pl" "T$n" || return 1
  _fx_seal "$p/payload/scripts/lib" "$pl" "$l"
  sp_bind "$d"
  sp_env "$d" "$SP_BASH" hooks/session-poker.sh start "T$n" > "$d/out/start.out" 2>&1
  printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$p/.bionic/tmp/watch-$SP_SID.state"
  ti="$(/usr/bin/grep -o 'dispatch: {.*}' "$d/out/start.out" | sed 's/^dispatch: //')"
  [ -n "$ti" ] || { echo "speed.sh: start printed no dispatch: $(tail -3 "$d/out/start.out")" >&2; return 1; }
  jq -n --arg s "$SP_SID" --arg cwd "$p" --argjson ti "$ti" \
    '{session_id:$s, cwd:$cwd, hook_event_name:"PreToolUse", tool_name:"Agent", tool_input:$ti, tool_use_id:"toolu_dispatch"}' > "$d/dispatch.json" || return 1
  [ "${2:-}" != dispatch ] || { sp_snap "$d"; return; }
  sp_env "$d" "$SP_BASH" hooks/dispatch-preflight.sh < "$d/dispatch.json" > "$d/out/launch.out" 2>&1
  /usr/bin/grep -q "|name=T$n|" "$p/.bionic/tmp/roster-$SP_SID.state" || { echo "speed.sh: the dispatch wall wrote no launch line" >&2; return 1; }
  sp_tree_link "$p" "$n" "$d/tree" || return 1
  echo "timing copy line" >> "$d/tree/README.md"
  git -C "$d/tree" -c user.name='Timing Copy' -c user.email=timing@example.invalid commit -qam "T$n: one line of README.md" || return 1
  sp_snap "$d" && git -C "$d/tree" rev-parse HEAD > "$d/snap/tree-head"
}

# sp_tree_link <proj> <n> <link> -> <link> made to the tree the launch of T<n> made, whatever its wave's prefix; 1, and no link,
# when it made none: a link may dangle, so it is made only to a folder that is there.
sp_tree_link() {
  local t
  t="$(ls -d "$1"/.worktrees/*-T"$2" 2>/dev/null | head -1)"
  [ -n "$t" ] && [ -d "$t" ] && ln -s "$t" "$3"
}

# sp_shell <file> -> SP_SHELL, the path its first line names after `#!`, as the host starts the hook (SPEED_HOOK_SHELL: another).
sp_shell() {
  local l
  IFS= read -r l < "$1" || :
  case "$l" in '#!'*) l="${l#??}"; SP_SHELL="${SPEED_HOOK_SHELL:-${l%% *}}" ;; *) sp_die "$1 has no shell named on its first line" ;; esac
}

# sp_cmd <command> <copy> -> SP_CMD, the words; SP_COPY, the copy's name; SP_IN, for a hook, the jq of its payload; SP_SHELL,
# the program that starts the command (a hook's own shell, else the tool's bash).
sp_cmd() {
  local d="$2" pk=hooks/session-poker.sh h
  SP_IN=""; SP_SHELL="$SP_BASH"
  case "$1" in
    resume) SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" resume "$(ls "$d/plain/proj/.bionic/docs/record/handoffs/"*.md 2>/dev/null | head -1)") ;;
    card)   SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" release-approval --preview "$d/plain/proj/$SP_PLAN_REL") ;;
    tick)   SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" tick) ;;
    check)  SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" current 6 --check) ;;
    sitrep) SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" sitrep) ;;
    close)  SP_COPY=plain; SP_CMD=("$SP_BASH" payload/scripts/close-out.sh "$d/plain/proj/$SP_PLAN_REL" check) ;;
    wall|stop|recorder|ruling|guard|engage|opening|permission|session-start)
      SP_COPY=plain; h="$(sp_hook "$1")"; sp_shell "$d/plain/proj/hooks/${h%% *}"; SP_CMD=("$SP_SHELL" "hooks/${h%% *}"); SP_IN="${h#* }" ;;
    dispatch) SP_COPY=dispatch; sp_shell "$d/dispatch/proj/hooks/dispatch-preflight.sh"; SP_CMD=("$SP_SHELL" hooks/dispatch-preflight.sh); SP_IN="$(cat "$d/dispatch/dispatch.json")" ;;
    watch-cold|watch-kept) SP_COPY=pr; SP_CMD=("$SP_BASH" "$pk" tick --watch) ;;
    ready)  SP_COPY=ready; SP_CMD=("$SP_BASH" -c 'cd "$1" && exec "$2" "$3" ready --within 1' _ "$d/ready/tree" "$SP_BASH" "$d/ready/proj/payload/scripts/spawn-worktree.sh") ;;
    *) echo "speed.sh: no command '$1' (resume card tick check sitrep close watch-cold watch-kept ready, or a hook: wall stop dispatch recorder ruling guard engage opening permission session-start)" >&2; exit 64 ;;
  esac
}

sp_hook() {
  case "$1" in
    wall) echo 'bash-walls.sh {hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:"git commit -m probe"}, tool_use_id:"toolu_probe"}' ;;
    stop) echo 'stop.sh {hook_event_name:"Stop", stop_hook_active:false}' ;;
    recorder) echo 'execution-recorder.sh {hook_event_name:"PostToolUse", tool_name:"Bash", tool_input:{command:"ls"}, tool_response:{stdout:"", stderr:""}, tool_use_id:"toolu_rec"}' ;;
    ruling) echo 'ruling-push.sh {hook_event_name:"PostToolUse", tool_name:"Bash", tool_input:{command:"ls"}, tool_response:{stdout:"", stderr:""}, tool_use_id:"toolu_rec"}' ;;
    guard) echo 'canonical-sdlc-governing-skill.sh {hook_event_name:"PreToolUse", tool_name:"Edit", tool_input:{file_path:($cwd + "/README.md"), old_string:"a", new_string:"b"}, tool_use_id:"toolu_edit"}' ;;
    engage) echo 'engage.sh {hook_event_name:"PreToolUse", tool_name:"Skill", tool_input:{skill:"bionic:canonical-sdlc"}, tool_use_id:"toolu_skill"}' ;;
    opening) echo 'opening-line.sh {hook_event_name:"PreToolUse", tool_name:"Skill", tool_input:{skill:"bionic:canonical-sdlc"}, tool_use_id:"toolu_skill"}' ;;
    permission) echo 'permission-answer.sh {hook_event_name:"PermissionRequest", tool_name:"Bash", tool_input:{command:"ls"}}' ;;
    session-start) echo 'session-start.sh {hook_event_name:"SessionStart", source:"resume"}' ;;
  esac
}

sp_input() {
  [ -n "$SP_IN" ] || { echo /dev/null; return 0; }
  jq -n --arg s "$SP_SID" --arg cwd "$1/proj" "{session_id:\$s, cwd:\$cwd} + $SP_IN" > "$1/out/$2.json" && echo "$1/out/$2.json"
}

sp_load1() { sysctl -n vm.loadavg 2>/dev/null | awk '{ print $2 }'; }

# sp_voidness <label> <out> <err> -> yes for a ready run that printed no `waiting:` line and no QUEUED, else no.
sp_voidness() {
  case "$1" in ready-*) ;; *) echo no; return 0 ;; esac
  /usr/bin/grep -q -e '^waiting: ' -e 'QUEUED' "$2" "$3" && echo no || echo yes
}

# sp_watched <copy | -> <command...> -> its exit, with SP_START, SP_WALL, SP_OWN, the cores it used, and GATE_BUSY, what else ran past
# the quiet bound in one reading, empty when quiet. The readings are gate_watch's, end to end, for the figure kept for all who ask leaves
# a gap where a burst would hide. gate_watched judges the busiest: the run's use, its processor seconds over its wall, comes off each by
# the part it covers. A copy's work left behind is let end before the reading after, and a reading mostly of that work is not judged.
sp_watched() {
  local c="$1" w p rc e d u TIMEFORMAT='%U %S'
  shift
  w="$(mktemp "${TMPDIR:-/tmp}/speed-watch.XXXXXX")" || sp_die "no file for the readings"
  gate_watch > "$w" 2>/dev/null < /dev/null & p=$!
  sp_read_from "$w" "$p" 0
  SP_START=$EPOCHREALTIME
  { time "$@" 2>&8 8>&-; } 8>&2 2> "$w.own"; rc=$?
  e=$EPOCHREALTIME
  [ "$c" = - ] || sp_settle "$c"
  d=$EPOCHREALTIME; sp_read_from "$w" "$p" "$d"
  { kill "$p"; wait "$p"; } 2>/dev/null
  u="$(awk '{ print $1 + $2 }' "$w.own")"
  read -r SP_WALL SP_OWN <<< "$(awk -v a="$SP_START" -v b="$e" -v u="$u" 'BEGIN { printf "%.2f %.2f", b - a, u / (b - a) }')"
  gate_watched "$w" "$SP_START" "$e" "$d" "$u"
  rm -f "$w" "$w.own"
  return "$rc"
}
# sp_read_from <readings> <watcher> <instant> -> once a reading begun at or past <instant> is in, or the watcher has ended.
sp_read_from() { until awk -v t="$3" '$1 >= t { f = 1 } END { exit !f }' "$1" || ! kill -0 "$2" 2>/dev/null; do sleep 0.1; done; }

sp_watch() {
  local o rc i
  [ $# -gt 0 ] || { echo "speed.sh: watch <program> [<args>]" >&2; exit 64; }
  o="$(mktemp "${TMPDIR:-/tmp}/speed-print.XXXXXX")" || sp_die "no file for the print"
  for i in 1 2; do
    sp_watched - "$@" > "$o"; rc=$?
    [ -n "$GATE_BUSY" ] || { cat "$o"; rm -f "$o"; return "$rc"; }
  done
  rm -f "$o"; echo "not measured: ${1##*/}: no quiet run in 2 tries; $GATE_BUSY"; return 75
}

sp_timeit() {
  local d="$1" lb="$2" in="$3" rc cb pb
  shift 3
  cb="$(cksum < "$(sp_log "$d")" | tr ' ' ':')"; pb="$(cksum < "$d/proj/$SP_PLAN_REL" | tr ' ' ':')"
  sp_watched "$d" sp_env "$d" "$@" < "$in" > "$d/out/$lb.out" 2> "$d/out/$lb.err"; rc=$?
  echo "label=$lb head=$(git -C "$d/proj" rev-parse --short=9 HEAD) dirty=$(git -C "$d/proj" status --porcelain | awk 'END { print NR }') rc=$rc wall=$SP_WALL start=$(date -r "${SP_START%.*}" '+%H:%M:%S %Z') log-before=$cb log-after=$(cksum < "$(sp_log "$d")" | tr ' ' ':') plan-before=$pb plan-after=$(cksum < "$d/proj/$SP_PLAN_REL" | tr ' ' ':') out-bytes=$(wc -c < "$d/out/$lb.out" | tr -d ' ') shell=$SP_SHELL own=$SP_OWN void=$([ -n "$GATE_BUSY" ] && echo "yes busy=[$GATE_BUSY]" || sp_voidness "$lb" "$d/out/$lb.out" "$d/out/$lb.err")" \
    | tee -a "$d/out/timings.log"
}

sp_look() {
  sp_restore "$1" && : > "$1/look" || sp_die "no look file"
  sp_env "$1" env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}" > /dev/null 2>&1
  sp_env "$1" env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}" > /dev/null 2>&1
  SP_CMD=(env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}")
}

# sp_median <name> <timing lines on stdin> -> the `median` line over the void=no lines, with their least, the void ones counted.
sp_median() {
  local lines walls nv nvoid
  lines="$(cat)"
  walls="$(printf '%s\n' "$lines" | /usr/bin/grep ' void=no' | sed 's/.* wall=\([0-9.]*\) .*/\1/' | sort -n)"
  nv="$(printf '%s\n' "$walls" | awk 'NF { n++ } END { print n + 0 }')"
  nvoid="$(printf '%s\n' "$lines" | /usr/bin/grep -c ' void=yes')"
  echo "median name=$1 runs=$nv void=$nvoid walls=[$(printf '%s\n' "$walls" | paste -sd' ' -)] median=$(printf '%s\n' "$walls" | sed -n "$(( (nv + 1) / 2 ))p") least=$(printf '%s\n' "$walls" | sed -n 1p)"
}

# sp_copies -> the folder of the copies to read: SPEED_DIR where it is given, an empty one as no folder, since a caller whose build failed
# hands that on; else the folder the last `build` named. Dies when no copies stand there.
sp_copies() {
  local d="${SPEED_DIR-$(cat "${TMPDIR:-/tmp}/bionic-speed-last" 2>/dev/null)}"
  [ -d "$d/plain/snap" ] || sp_die "no copies built at '$d'; run: bash tools/speed.sh build"
  printf '%s\n' "$d"
}

sp_time() {
  local name="${1:-}" runs="${2:-3}" d c in=/dev/null look="" i=0 valid=0 line all="" within="" busy=""
  [ -n "$name" ] || { echo "speed.sh: time <command> [<runs>]" >&2; exit 64; }
  d="$(sp_copies)" || exit 1
  sp_cmd "$name" "$d"; c="$d/$SP_COPY"; in="$(sp_input "$c" "$name")" || sp_die "no payload for $name"
  [ "$name" != watch-kept ] || { sp_look "$c"; look="$c/look"; }
  while [ "$valid" -lt "$runs" ] && [ "$i" -lt "$(( runs * 2 ))" ]; do
    [ -n "$look" ] || sp_restore "$c" || sp_die "the snapshot of $c was not put back"
    i=$((i + 1)); line="$(sp_timeit "$c" "$name-$((valid + 1))" "$in" "${SP_CMD[@]}")"; all="$all$line"$'\n'
    case "$line" in
      *' busy=['*) busy="${line##* busy=[}"; busy="${busy%%]*}"; echo "speed.sh: $name, try $i, is void: $busy" >&2 ;;
      *' void=yes'*) echo "speed.sh: $name, try $i, printed no 'waiting:' or QUEUED line, so it did not stop before its suites; the run is void" >&2 ;;
      *) valid=$((valid + 1)); printf '%s\n' "$line"
         if [ -n "${SPEED_WITHIN:-}" ] && awk -v w="$(printf '%s\n' "$line" | sed -n 's/.* wall=\([0-9.]*\) .*/\1/p')" -v b="$SPEED_WITHIN" \
           'BEGIN { exit !(w != "" && w + 0 <= b + 0) }'; then within=1; break; fi ;;
    esac
  done
  sp_restore "$c"
  if [ "$valid" -lt "$runs" ] && [ -z "$within" ]; then
    [ -z "$busy" ] || { echo "not measured: $name: $valid quiet runs of the $runs asked, in $i tries; $busy"; return 75; }
    echo "speed.sh: $name made $valid valid runs of the $runs asked in $i tries"
  fi
  printf '%s' "$all" | sp_median "$name" | tee -a "$c/out/timings.log"
}

# sp_pairs <command...> -> the command run SP_PAIRS times for each of two versions, `last <n>` or `this <n>` added to its words. The
# version that goes first changes each time, so neither is always the one the machine is warm for; no answer ends the count early.
SP_PAIRS=5
sp_pairs() {
  local _sp_n _sp_v   # the command may be a function, which sees these names
  for ((_sp_n = 1; _sp_n <= SP_PAIRS; _sp_n++)); do
    for _sp_v in $([ $((_sp_n % 2)) = 1 ] && echo last this || echo this last); do "$@" "$_sp_v" "$_sp_n"; done
  done
}

# sp_count <command> -> the programs one run of the command starts, from its snapshot (sp_traced).
sp_count() {
  local name="${1:-}" d c in
  [ -n "$name" ] || { echo "speed.sh: count <command>" >&2; exit 64; }
  d="$(sp_copies)" || exit 1
  sp_cmd "$name" "$d"; c="$d/$SP_COPY"; in="$(sp_input "$c" "$name")" || sp_die "no payload for $name"
  if [ "$name" = watch-kept ]; then sp_look "$c"; else sp_restore "$c" || sp_die "the snapshot of $c was not put back"; fi
  sp_traced "$c" "$name" "$in" "${SP_CMD[@]}"
  sp_restore "$c"
}

# sp_count_env <file> -> a BASH_ENV file whose DEBUG trap writes to fd 9, behind the record mark, each command word that is a file.
sp_count_env() {
  cat > "$1" <<'E1'
set -T
exec 63>/dev/null
_zB=" $(compgen -b; compgen -k) "
_zB="${_zB//$'\n'/ }"
_zp=$'[\\\\"\'`$()[:space:]]*'
_za() {
  local n="${1%%=*}"
  case "$1" in [A-Za-z_]*=*) ;; *) return 1 ;; esac
  n="${n%+}"; n="${n%%\[*}"
  case "$n" in *[!A-Za-z0-9_]*) return 1 ;; esac
  return 0
}
_zw() {
  local s="${_zc#"${_zc%%[![:space:]]*}"}" r p ch nx q="" qp="" d=0 w=""
  _zv=""
  if [ -z "$s" ]; then _zc=""; return 1; fi
  r="$s"
  while [ -n "$r" ]; do
    if [ "$q" = "'" ]; then
      p="${r%%\'*}"
      if [ "$p" = "$r" ]; then w="$w$r"; r=""; break; fi
      w="$w$p'"; r="${r:${#p}+1}"; q="$qp"; continue
    fi
    p="${r%%$_zp}"
    if [ "$p" = "$r" ]; then w="$w$r"; r=""; break; fi
    w="$w$p"; r="${r:${#p}}"; ch="${r:0:1}"; r="${r:1}"
    case "$ch" in
      \\) w="$w$ch${r:0:1}"; r="${r:1}" ;;
      \') if [ -z "$q" ] || [ "$d" -gt 0 ]; then qp="$q"; q="'"; fi; w="$w$ch" ;;
      \") if [ "$q" = '"' ]; then q=""; else q='"'; fi; w="$w$ch" ;;
      '$') nx="${r:0:1}"
        if [ "$nx" = "(" ]; then d=$((d + 1)); w="$w\$("; r="${r:1}"
        else w="$w$ch"; fi ;;
      '(') if [ "$d" -gt 0 ]; then d=$((d + 1)); fi; w="$w$ch" ;;
      ')') if [ "$d" -gt 0 ]; then d=$((d - 1)); fi; w="$w$ch" ;;
      *) if [ -z "$q" ] && [ "$d" -eq 0 ]; then r="$ch$r"; break; fi; w="$w$ch" ;;
    esac
  done
  _zv="$w"; _zc="$r"
  return 0
}
_zf() {
  declare -F "$1" >&63 2>&63 && return 0
  case "$_zB" in *" $1 "*) return 0 ;; esac
  type -P "$1" >&63 2>&63 && printf '\037 ;; %s\n' "$1" >&87
  return 0
}
_zs() {
  local _zc="$1" _zv _zx _zy _zn
  shift
  while _zw; do
    if _za "$_zv"; then continue; fi
    case "$_zv" in
      exec)
        while _zw; do case "$_zv" in -*) ;; *) break ;; esac; done
        if [ -z "$_zv" ] || _za "$_zv"; then return 0; fi ;;
    esac
    _zy="$_zv"
    case "$_zy" in *'$('*|*'`'*) return 0 ;; esac
    _zy="${_zy//[\"\'\\]/}"
    _zx=""
    while :; do
      case "$_zy" in *\$*) ;; *) _zx="$_zx$_zy"; break ;; esac
      _zx="$_zx${_zy%%\$*}"; _zy="${_zy#*\$}"
      case "$_zy" in
        \{*) _zn="${_zy#\{}"; _zn="${_zn%%\}*}"; _zy="${_zy#*\}}" ;;
        [@*]*) _zn=1; _zy="${_zy#?}" ;;
        [0-9]*) _zn="${_zy:0:1}"; _zy="${_zy#?}" ;;
        [A-Za-z_]*) _zn="${_zy%%[!A-Za-z0-9_]*}"; _zy="${_zy#"$_zn"}" ;;
        *) return 0 ;;
      esac
      case "$_zn" in ''|*[!A-Za-z0-9_]*) return 0 ;; esac
      _zx="$_zx${!_zn-}"
    done
    _zx="${_zx%%[[:space:]]*}"
    if [ -n "$_zx" ]; then
      case "$_zx" in [0-9\<\>\(\)\{\}\!\]\[]*) ;; *) _zf "$_zx" ;; esac
      return 0
    fi
  done
  return 0
}
_zr() {
  _zc="$1"; shift
  while :; do
    _zx="${_zc%% *}"
    case "$_zx" in
      '['|local|read|case|printf|return|shift|:) return 0 ;;
      *=*)
        case "$_zc" in *\ *) ;; *) return 0 ;; esac
        case "${_zx#*=}" in
          *[\"\'\\\`\$\(\)]*)
            case "$_zc" in *[\"\'\)]\ [A-Za-z_./\$\"\']*) _zs "$_zc" "$@" ;; esac
            return 0 ;;
        esac
        _zc="${_zc#"$_zx"}"; _zc="${_zc#"${_zc%%[! ]*}"}"
        [ -n "$_zc" ] && continue
        return 0 ;;
      '[['|'(('|declare|echo|set|true|false|for|if|while|'!'|'{'|'}'|'('|')'|[0-9]*|'<'*|'>'*) return 0 ;;
    esac
    break
  done
  case "$_zx" in exec|\"*|\'*|*\$*|*\\*|*\`*) _zs "$_zc" "$@"; return 0 ;; esac
  _zf "$_zx"
}
trap 'case "$BASH_COMMAND" in [\$\"]*) _zr "$BASH_COMMAND" "$@" ;; *) _zr "$BASH_COMMAND" ;; esac' DEBUG
E1
}

# sp_count_awk <file> -> the reader of a trace: a record's program, past assignments and exec, words read as the shell quotes.
sp_count_awk() {
  cat > "$1" <<'E2'
function word(s, i,   n, j, k, b, ch) {
  n = length(s)
  while (i <= n && substr(s, i, 1) == " ") i++
  W0 = i
  while (i <= n) {
    ch = substr(s, i, 1)
    if (ch == " ") break
    if (ch == "\\") { i += 2; continue }
    if (ch != "'") { j = match(substr(s, i), /^[^ '\\]+/); i += j ? RLENGTH : 1; continue }
    j = i + 1
    while ((k = index(substr(s, j), "'")) > 0) {
      j += k - 1; b = 0
      if (substr(s, i - 1, 1) == "$") while (substr(s, j - 1 - b, 1) == "\\") b++
      if (b % 2 == 0) break
      j++
    }
    i = k > 0 ? j + 1 : n + 1
  }
  WEND = i
  return substr(s, W0, i - W0)
}
# a poll's sleep is counted by the clock it waits on, not by the work, so it is no start here
BEGIN { while ((getline x < F) > 0) skip[x] = 1; while ((getline x < B) > 0) skip[x] = 1; skip["sleep"] = 1 }
{
  m = split($0, r, /\037+ ;; /)
  for (j = 2; j <= m; j++) {
    s = r[j]; p = ""
    if (match(s, /^[A-Za-z0-9_.\/+:@-]+( |$)/)) { p = substr(s, 1, RLENGTH - (substr(s, RLENGTH, 1) == " ")); if (p == "exec") p = "" }
    if (p == "") {
      i = 1
      while (1) {
        w = word(s, i); i = WEND
        if (w == "") break
        if (w ~ /^[A-Za-z_][A-Za-z0-9_]*(\[.*\])?\+?=/) continue
        if (w == "exec") while (w ~ /^(exec|-)/) { w = word(s, i); i = WEND }
        p = w; break
      }
    }
    gsub(/^'|'$/, "", p)
    if (p == "" || (p in skip) || p ~ /^[][(){}!<>0-9]/) continue
    sub(/.*\//, "", p); c[p]++; t++
  }
}
# log_read: the command's reads of the log; loaded adds the hold's facts file
END { while ((getline x < K) > 0) { split(x, kv, " "); if (kv[1] == "bytes") { ld += kv[3]; if (kv[2] != "reader_fold_load") lb += kv[3] } }
  printf "starts=%d rc=%d log_read=%d loaded=%d shell=%s\n", t, rc, lb, ld, S; for (p in c) printf "%d %s\n", c[p], p | "sort -rn | head -10"; close("sort -rn | head -10") }
E2
}

# sp_traced <copy> <label> <stdin> <command…> -> the command run once under SP_SHELL, its program starts counted (a lower bound):
# `starts= rc= log_read= loaded= shell=`, then the ten most started. A bash before 4.1 has no BASH_XTRACEFD: sp_count_env traces it.
sp_traced() {
  local c="$1" name="$2" in="$3" tr rc v ea=()
  shift 3
  /usr/bin/grep -rhoE '^[[:space:]]*(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)' "$c/proj/hooks" "$c/proj/payload/scripts" \
    | sed -E 's/^[[:space:]]*(function[[:space:]]+)?//; s/[[:space:]]*\(\)$//' | sort -u > "$c/out/count-funcs"
  "$SP_SHELL" -c 'compgen -b; compgen -k' > "$c/out/count-builtins"
  v="$("$SP_SHELL" -c 'echo ${BASH_VERSINFO[0]:-0}${BASH_VERSINFO[1]:-0}')"
  if [ "${v:-0}" -ge 41 ]; then
    ea=(PS4=$'\037 ;; ' BASH_XTRACEFD=87 SHELLOPTS=braceexpand:hashall:interactive-comments:xtrace)
  else
    sp_count_env "$c/out/count-$name.env"; ea=(-u SHELLOPTS -u BASH_XTRACEFD BASH_ENV="$c/out/count-$name.env")
  fi
  sp_count_awk "$c/out/count-$name.awk"
  tr="$c/out/count-$name.trace"
  # Each record opens with a mark no traced word holds, on a descriptor no hook uses: a job of theirs closes 9.
  mkdir -p "$c/plugins"
  : > "$c/out/count-$name.bytes"
  # A count is of the whole path, so no deadline may end it: tracing slows a hook past its own on a busy machine, and a cut
  # count reads low. A shell cannot trap a signal ignored at its start, so the hook's alarm (lib/context.sh) never fires.
  ( trap '' ALRM; exec 87> "$tr"; sp_env "$c" env "${ea[@]}" BIONIC_COUNT="$c/out/count-$name.bytes" BIONIC_PLUGINS_DIR="$c/plugins" BIONIC_PRESSURE_RING="$c/pressure.ring" BIONIC_PROBE_FREE_MB=8192 \
      BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 \
      BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 "$@" < "$in" > "$c/out/count-$name.out" 2> "$c/out/count-$name.err" ); rc=$?
  LC_ALL=C awk -v F="$c/out/count-funcs" -v B="$c/out/count-builtins" -v rc="$rc" -v K="$c/out/count-$name.bytes" -v S="$SP_SHELL" -f "$c/out/count-$name.awk" "$tr"
  rm -f "$tr"
}

sp_parts() {
  local rows="${1:-100}" cmds=("${@:4}") ln b d c o i x t0 t1
  [ "${#cmds[@]}" -gt 0 ] || cmds=(tick card resume sitrep check stop wall)
  b="${SPEED_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/speed.XXXXXX")}" && mkdir -p "$b" || sp_die "no folder $b"
  for ln in "${2:-1500}" "${3:-11700}"; do
    d="$b/l$ln"; ( SPEED_DIR="$d"; sp_build "$rows" "$ln" ) > "$b/build-$ln.log" 2>&1 || sp_die "the build at $ln lines failed"
    for c in "${cmds[@]}"; do
      o="$( ( SPEED_DIR="$d"; sp_count "$c"; sp_time "$c" "${SPEED_RUNS:-3}" ) 2>&1 | /usr/bin/grep -e '^starts=' -e '^median ' -e '^not measured: ')"
      t0=$EPOCHREALTIME; for ((i = 0; i < 300; i++)); do x=$(/usr/bin/true); done; t1=$EPOCHREALTIME
      sp_cmd "$c" "$d"
      awk -v sh="$SP_SHELL" -v c="$c" -v r="$rows" -v nl="$(awk 'END { print NR }' "$(sp_log "$d/plain")")" -v t0="$t0" -v t1="$t1" -v l1="$(sp_load1)" '
        /^starts=/ { n = substr($1, 8); lr = substr($3, 10); ld = substr($4, 8) }
        /^median/ { for (i = 1; i <= NF; i++) if ($i ~ /^median=./) w = substr($i, 8) }
        END { if (n == "" || lr == "" || ld == "" || w == "") exit 1; m = (t1 - t0) * 1000 / 300
          printf "parts cmd=%s rows=%d lines=%d starts=%d start_ms=%.2f starts_s=%.2f shell_s=%.2f wall_s=%.2f log_read=%d shell=%s loaded=%d load1=%s\n", c, r, nl, n, m, n * m / 1000, w - n * m / 1000, w, lr, sh, ld, l1 }' <<< "$o" \
        || sp_die "$c at $ln lines gave no starts, log_read or wall: $o"
    done
  done
}

[ "${BASH_SOURCE[0]}" = "$0" ] || return 0
case "${1:-}" in
  build) shift; sp_build "$@" ;;
  time) shift; sp_time "$@" ;;
  count) shift; sp_count "$@" ;;
  watch) shift; sp_watch "$@" ;;
  parts) shift; sp_parts "$@" ;;
  *) echo "speed.sh: build [<rows>] [<lines>] [<commit>] | time <command> [<runs>] | count <command> | watch <program> [<args>] | parts [<rows> <short> <long> [<cmd>…]]" >&2; exit 64 ;;
esac
