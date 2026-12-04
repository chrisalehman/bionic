#!/bin/bash
# tools/speed.sh — the timing protocol, on a run the generator writes
#     bash tools/speed.sh build [<rows>] [<lines>]   the copies built under SPEED_DIR (default: a new scratch folder)
#     bash tools/speed.sh time <command> [<runs>]     one command timed on its copy, the middle of <runs> (default 3)
#     bash tools/speed.sh count <command>             the programs one run of it starts (sp_traced, below) and the bytes
#                                                     of the log its reads took (`log_read=`, from BIONIC_COUNT's `bytes` lines)
#     bash tools/speed.sh parts [<rows> <short> <long> [<command>…]]
#                                                     one line a command and length: its starts, the time they cost at a
#                                                     start measured in the same run, the shell's own time (the whole less
#                                                     the starts' cost), and the log bytes read; builds both lengths first
# Commands (sp_cmd): resume, card, tick, check, sitrep, close on the plain copy; watch-cold, watch-kept on the pr copy;
# ready on the ready copy (a run that prints neither a `waiting:` line nor QUEUED did not stop before the suites: void).
# Hooks with a registered limit are fed on the plain copy the payload the host hands them (sp_hook).
# `time` and `count` read the copies at SPEED_DIR, else the folder the last `build` under this TMPDIR named.
# `build` clones HEAD (sharing objects) and writes in it the run of tests/lib/fixture-run.sh, <rows> rows (100) and about
# <lines> lines (5850): the plain copy (Step 8, integrate row open, a handoff); the pr copy adds a pull request, an
# origin whose main is the run's base and a stand-in `gh` answering OPEN; the ready copy is sp_ready_setup's.
# No verb runs against the live project. Every run has the environment scrubbed (CLAUDE_PROJECT_DIR, CLAUDE_PLUGIN_ROOT,
# CLAUDE_PLUGIN_DATA unset), a TMPDIR, gate store and config folder of the copy's own, and starts from the snapshot
# (sp_snap), one at a time, once the one-minute load is under half the cores (polled every 10 s, SPEED_LOAD_WAIT seconds
# at most, default 600). Each run appends one line to <copy>/out/timings.log and keeps its print in <copy>/out/<label>.out
# and .err; the runs end in a `median` line over the valid ones, which prints how many were void. A void run is run again
# until <runs> are valid or 2 x <runs> were made.
# EXITS. 0 done; 1 a step failed (named on stderr); 64 a usage fault.

set -u
if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "${BASH_VERSINFO[0]}" -lt 5 ] && [ -x /opt/homebrew/bin/bash ]; then exec /opt/homebrew/bin/bash "$0" "$@"; fi
SP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SP_BASH="${SPEED_BASH:-/opt/homebrew/bin/bash}"; [ -x "$SP_BASH" ] || SP_BASH="$(command -v bash)"
SP_SID=f1x7c0de-0000-4000-8000-00000000a001
SP_PLAN_REL=.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md
SP_REC_REL=.bionic/docs/record/wave-01-fx
. "$SP_ROOT/tests/lib/fixture-run.sh"

sp_die() { echo "speed.sh: $*" >&2; exit 1; }

sp_env() {
  local d="$1"; shift
  ( cd "$d/proj" && exec env -u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR \
      -u BIONIC_HOOKS_DIR PATH="$d/bin:$(dirname "$SP_BASH"):$PATH" TMPDIR="$d/tmpdir/" CLAUDE_CODE_SESSION_ID="$SP_SID" \
      CLAUDE_CONFIG_DIR="$d/config" BIONIC_GATE_DIR="$d/gate" "$@" )
}

sp_snap() {
  local d="$1" p="$1/proj"
  rm -rf "$d/snap" && mkdir -p "$d/snap/handoffs" || return 1
  cp -R "$p/$SP_REC_REL" "$d/snap/rec" && cp -R "$p/.bionic/tmp" "$d/snap/tmp" && cp "$p/$SP_PLAN_REL" "$d/snap/plan" || return 1
  [ ! -d "$p/.bionic/docs/record/handoffs" ] || cp -R "$p/.bionic/docs/record/handoffs/." "$d/snap/handoffs/" || return 1
  [ ! -d "$p/.git/bionic-seal" ] || cp -R "$p/.git/bionic-seal" "$d/snap/seal"
}
sp_restore() {
  local d="$1" p="$1/proj" t
  for t in "$p"/.bionic/tmp/landing/*; do [ ! -e "$t" ] || git -C "$p" worktree remove --force "$t" >/dev/null 2>&1; done
  rm -rf "$p/$SP_REC_REL" "$p/.bionic/docs/record/handoffs" "$p/.bionic/tmp" "$p/.git/bionic-seal"
  git -C "$p" worktree prune
  cp -R "$d/snap/rec" "$p/$SP_REC_REL" && cp -R "$d/snap/tmp" "$p/.bionic/tmp" && cp "$d/snap/plan" "$p/$SP_PLAN_REL" || return 1
  if [ -n "$(ls -A "$d/snap/handoffs" 2>/dev/null)" ]; then
    mkdir -p "$p/.bionic/docs/record/handoffs" && cp -R "$d/snap/handoffs/." "$p/.bionic/docs/record/handoffs/" || return 1
  fi
  [ ! -d "$d/snap/seal" ] || cp -R "$d/snap/seal" "$p/.git/bionic-seal"
  [ ! -f "$d/snap/tree-head" ] || git -C "$d/tree" reset -q --hard "$(cat "$d/snap/tree-head")"
  rm -rf "$d/tmpdir" "$d/gate" && mkdir -p "$d/tmpdir" "$d/gate"
}

sp_bind() {
  printf 'plan=none\nengaged_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$1/proj/.bionic/tmp/engaged-$SP_SID.state"
  sp_env "$1" "$SP_BASH" hooks/session-poker.sh bind "$1/proj/$SP_PLAN_REL" > "$1/out/bind.out" 2>&1 || sp_die "the bind of $1 failed: $(tail -1 "$1/out/bind.out")"
  printf 'cwd=%s\n' "$1/proj" > "$1/proj/.bionic/tmp/loaded-$SP_SID.state"
}

sp_build() {
  local rows="${1:-100}" lines="${2:-5850}" d p pl cut row
  d="${SPEED_DIR:-}"; [ -n "$d" ] || d="$(mktemp -d "${TMPDIR:-/tmp}/speed.XXXXXX")" || sp_die "no scratch folder"
  mkdir -p "$d" && d="$(cd "$d" && pwd -P)" || sp_die "no folder $d"
  rm -rf "$d/plain" "$d/pr" "$d/ready"; mkdir -p "$d/plain/out" "$d/plain/tmpdir" "$d/plain/gate" "$d/plain/config" "$d/plain/bin"
  git clone -q --shared "$SP_ROOT" "$d/plain/proj" && git -C "$d/plain/proj" checkout -q -B main "$(git -C "$SP_ROOT" rev-parse HEAD)" \
    || sp_die "no checkout of $SP_ROOT"
  p="$d/plain/proj"
  FIXTURE_LIB="$p/payload/scripts/lib" FIXTURE_JOBS="${FIXTURE_JOBS:-16}" fixture_run "$p" "$rows" "$lines" 8 > "$d/plain/out/fixture.out" \
    || sp_die "the fixture was not built"
  cp -R "$d/plain" "$d/pr" && cp -R "$d/plain" "$d/ready" || sp_die "the copies were not made"
  sp_bind "$d/plain"
  printf 'Summary\n- A timing copy of a generated run, written so that resume has a handoff to read.\nGoal\n- Time resume.\nState\n- Nothing here is real work.\nNext\n- Resume the copy.\n' \
    | sp_env "$d/plain" "$SP_BASH" hooks/session-poker.sh handoff 'timing copy' > "$d/plain/out/handoff.out" 2>&1 || sp_die "no handoff was written"
  sp_snap "$d/plain" || sp_die "no snapshot of the plain copy"
  pl="$d/pr/proj/$SP_PLAN_REL"
  ( . "$d/pr/proj/payload/scripts/lib/line.sh" && . "$d/pr/proj/payload/scripts/lib/log.sh" \
    && line_published_event "$pl" part=pr url=https://example.invalid/pull/1 branch=wave/01-fx "commit=$(git -C "$d/pr/proj" rev-parse wave/01-fx)" base=main by=publish ) \
    || sp_die "the request was not recorded"
  FIXTURE_LIB="$d/pr/proj/payload/scripts/lib" _fx_seal "$d/pr/proj/payload/scripts/lib" "$pl" "$d/pr/proj/$SP_REC_REL/run.log"
  git init -q --bare "$d/pr/origin.git" && git -C "$d/pr/proj" push -q "$d/pr/origin.git" "$(git -C "$d/pr/proj" rev-parse main):refs/heads/main" \
    && git -C "$d/pr/proj" remote set-url origin "$d/pr/origin.git" || sp_die "no origin for the pr copy"
  printf '#!/bin/sh\nprintf "OPEN -\\n"\n' > "$d/pr/bin/gh"; chmod +x "$d/pr/bin/gh"
  sp_bind "$d/pr"; sp_snap "$d/pr" || sp_die "no snapshot of the pr copy"
  sp_ready_setup "$d/ready" || sp_die "the ready copy was not set up"
  printf '%s\n' "$d" 2>/dev/null > "${TMPDIR:-/tmp}/bionic-speed-last" || :
  echo "built: $d"
  for row in plain pr ready; do
    echo "$row: log $(awk 'END { print NR }' "$d/$row/proj/$SP_REC_REL/run.log") lines, $(wc -c < "$d/$row/proj/$SP_REC_REL/run.log" | tr -d ' ') bytes; plan $(cksum < "$d/$row/proj/$SP_PLAN_REL")"
  done
}

sp_ready_setup() {
  local d="$1" p="$1/proj" pl="$1/proj/$SP_PLAN_REL" l="$1/proj/$SP_REC_REL/run.log" cut last n ti
  cut="$(awk '/^run\/v1\|ev=ask\|key=approve:release\|/ { print NR - 1; exit }' "$l")"
  [ -n "$cut" ] && head -n "$cut" "$l" > "$l.cut" && mv "$l.cut" "$l" || return 1
  n="$(awk '/^\| T[0-9]+ \|/ { n++ } END { print n + 1 }' "$pl")"
  last="$(awk '/^## Tasks/ { t = 1; next } t && /^## / { exit } t && /^\| T[0-9]+ / { k = NR } END { print k }' "$pl")"
  awk -v k="$last" -v r="| T$n | 7 | build | The timing row. One line of README.md changes, so a writer has a tree to land; no work of the run. complexity: standard | — | 15 | REQ-1 | README.md, .bionic/docs/record/wave-01-fx/T$n.md | record/wave-01-fx/T$n.md |" \
    '{ print } NR == k { print r }' "$pl" > "$pl.new" && mv "$pl.new" "$pl" || return 1
  printf '\n## T%s — The timing row\n\nsuites: `shell-lint.test.sh`\nlands-on: `shell-lint.test.sh`\n\nA fixture of the timing copy: the writer changes one line of README.md and lands it.\n' "$n" >> "$pl"
  _fx_seal "$p/payload/scripts/lib" "$pl" "$l"
  sp_bind "$d"
  sp_env "$d" "$SP_BASH" hooks/session-poker.sh start "T$n" > "$d/out/start.out" 2>&1
  printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$p/.bionic/tmp/watch-$SP_SID.state"
  ti="$(/usr/bin/grep -o 'dispatch: {.*}' "$d/out/start.out" | sed 's/^dispatch: //')"
  [ -n "$ti" ] || { echo "speed.sh: start printed no dispatch: $(tail -3 "$d/out/start.out")" >&2; return 1; }
  jq -n --arg s "$SP_SID" --arg cwd "$p" --argjson ti "$ti" \
    '{session_id:$s, cwd:$cwd, hook_event_name:"PreToolUse", tool_name:"Agent", tool_input:$ti, tool_use_id:"toolu_dispatch"}' > "$d/dispatch.json" || return 1
  sp_traced "$d" dispatch "$d/dispatch.json" "$SP_BASH" hooks/dispatch-preflight.sh > "$d/out/count-dispatch.kept"
  /usr/bin/grep -q "|name=T$n|" "$p/.bionic/tmp/roster-$SP_SID.state" || { echo "speed.sh: the dispatch wall wrote no launch line" >&2; return 1; }
  ln -s "$p/.worktrees/01-T$n" "$d/tree" 2>/dev/null || ln -s "$(ls -d "$p"/.worktrees/*T$n 2>/dev/null | head -1)" "$d/tree" || return 1
  echo "timing copy line" >> "$d/tree/README.md"
  git -C "$d/tree" -c user.name='Timing Copy' -c user.email=timing@example.invalid commit -qam "T$n: one line of README.md" || return 1
  sp_snap "$d" && git -C "$d/tree" rev-parse HEAD > "$d/snap/tree-head"
}

# sp_cmd <command> <copy> -> SP_CMD, the words; SP_COPY, the copy's name; SP_IN, for a hook, the jq of its payload.
sp_cmd() {
  local d="$2" pk=hooks/session-poker.sh h
  SP_IN=""
  case "$1" in
    resume) SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" resume "$(ls "$d/plain/proj/.bionic/docs/record/handoffs/"*.md 2>/dev/null | head -1)") ;;
    card)   SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" release-approval --preview "$d/plain/proj/$SP_PLAN_REL") ;;
    tick)   SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" tick) ;;
    check)  SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" current 6 --check) ;;
    sitrep) SP_COPY=plain; SP_CMD=("$SP_BASH" "$pk" sitrep) ;;
    close)  SP_COPY=plain; SP_CMD=("$SP_BASH" payload/scripts/close-out.sh "$d/plain/proj/$SP_PLAN_REL" check) ;;
    wall|stop|recorder|ruling|guard|engage|opening|permission|session-start)
      SP_COPY=plain; h="$(sp_hook "$1")"; SP_CMD=("$SP_BASH" "hooks/${h%% *}"); SP_IN="${h#* }" ;;
    dispatch) SP_COPY=ready; SP_CMD=(cat "$d/ready/out/count-dispatch.kept") ;;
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

# sp_voidness <label> <out> <err> -> yes for a ready run that printed neither a `waiting:` line nor QUEUED, else no.
sp_voidness() {
  case "$1" in ready-*) ;; *) echo no; return 0 ;; esac
  /usr/bin/grep -q -e '^waiting: ' -e 'QUEUED' "$2" "$3" && echo no || echo yes
}

sp_timeit() {
  local d="$1" lb="$2" in="$3" n=0 half t0 t1 rc l1b l1a ldb lda sb sa cb pb q
  shift 3
  half=$(( $(sysctl -n hw.ncpu 2>/dev/null || echo 8) / 2 ))
  while [ "$n" -lt "$(( ${SPEED_LOAD_WAIT:-600} / 10 ))" ] && ! awk -v l="$(sp_load1)" -v h="$half" 'BEGIN { exit !(l < h) }'; do sleep 10; n=$((n + 1)); done
  ldb="$(sysctl -n vm.loadavg | tr -d '{}' | awk '{ $1 = $1; print }')"; l1b="$(sp_load1)"; sb="$(pgrep -f 'tests/run.sh' | awk 'END { print NR }')"
  cb="$(cksum < "$d/proj/$SP_REC_REL/run.log" | tr ' ' ':')"; pb="$(cksum < "$d/proj/$SP_PLAN_REL" | tr ' ' ':')"
  t0=$EPOCHREALTIME
  sp_env "$d" "$@" < "$in" > "$d/out/$lb.out" 2> "$d/out/$lb.err"; rc=$?
  t1=$EPOCHREALTIME
  lda="$(sysctl -n vm.loadavg | tr -d '{}' | awk '{ $1 = $1; print }')"; l1a="$(sp_load1)"; sa="$(pgrep -f 'tests/run.sh' | awk 'END { print NR }')"
  q=no; awk -v a="$l1b" -v b="$l1a" -v h="$half" 'BEGIN { exit !(a < h && b < h + 1) }' && q=yes
  echo "label=$lb head=$(git -C "$d/proj" rev-parse --short=9 HEAD) dirty=$(git -C "$d/proj" status --porcelain | awk 'END { print NR }') rc=$rc wall=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", b - a }') start=$(date -r "${t0%.*}" '+%H:%M:%S %Z') waited-for-load=$((n * 10))s load-before=[$ldb] load-after=[$lda] suites=$sb,$sa log-before=$cb log-after=$(cksum < "$d/proj/$SP_REC_REL/run.log" | tr ' ' ':') plan-before=$pb plan-after=$(cksum < "$d/proj/$SP_PLAN_REL" | tr ' ' ':') out-bytes=$(wc -c < "$d/out/$lb.out" | tr -d ' ') quiet=$q void=$(sp_voidness "$lb" "$d/out/$lb.out" "$d/out/$lb.err")" \
    | tee -a "$d/out/timings.log"
}

sp_look() {
  sp_restore "$1" && : > "$1/look" || sp_die "no look file"
  sp_env "$1" env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}" > /dev/null 2>&1
  sp_env "$1" env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}" > /dev/null 2>&1
  SP_CMD=(env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}")
}

# sp_median <name> <timing lines on stdin> -> the `median` line over the lines marked void=no, with the void ones counted.
sp_median() {
  local lines walls nv nvoid
  lines="$(cat)"
  walls="$(printf '%s\n' "$lines" | /usr/bin/grep ' void=no' | sed 's/.* wall=\([0-9.]*\) .*/\1/' | sort -n)"
  nv="$(printf '%s\n' "$walls" | awk 'NF { n++ } END { print n + 0 }')"
  nvoid="$(printf '%s\n' "$lines" | /usr/bin/grep -c ' void=yes')"
  echo "median name=$1 runs=$nv void=$nvoid walls=[$(printf '%s\n' "$walls" | paste -sd' ' -)] median=$(printf '%s\n' "$walls" | sed -n "$(( (nv + 1) / 2 ))p") quiet-runs=$(printf '%s\n' "$lines" | /usr/bin/grep ' void=no' | /usr/bin/grep -c 'quiet=yes')"
}

sp_time() {
  local name="${1:-}" runs="${2:-3}" d c in=/dev/null look="" i=1 valid=0 line all=""
  [ -n "$name" ] || { echo "speed.sh: time <command> [<runs>]" >&2; exit 64; }
  d="${SPEED_DIR:-$(cat "${TMPDIR:-/tmp}/bionic-speed-last" 2>/dev/null)}"
  [ -d "${d:-}/plain/snap" ] || sp_die "no copies built at '${d:-}'; run: bash tools/speed.sh build"
  sp_cmd "$name" "$d"; c="$d/$SP_COPY"; in="$(sp_input "$c" "$name")" || sp_die "no payload for $name"
  [ "$name" != dispatch ] || sp_die "the launch is made once, by the build; its count is kept, and it has no time"
  [ "$name" != watch-kept ] || { sp_look "$c"; look="$c/look"; }
  while [ "$valid" -lt "$runs" ] && [ "$i" -le "$(( runs * 2 ))" ]; do
    [ -n "$look" ] || sp_restore "$c" || sp_die "the snapshot of $c was not put back"
    line="$(sp_timeit "$c" "$name-$i" "$in" "${SP_CMD[@]}")"; printf '%s\n' "$line"; all="$all$line"$'\n'
    case "$line" in
      *' void=yes'*) echo "speed.sh: $name-$i printed no 'waiting:' or QUEUED line, so it did not stop before its suites; the run is void" ;;
      *) valid=$((valid + 1)) ;;
    esac
    i=$((i + 1))
  done
  sp_restore "$c"
  [ "$valid" -ge "$runs" ] || echo "speed.sh: $name made $valid valid runs of the $runs asked in $(( i - 1 )) tries"
  printf '%s' "$all" | sp_median "$name" | tee -a "$c/out/timings.log"
}

# sp_count <command> -> the programs one run of the command starts, from its snapshot (sp_traced).
sp_count() {
  local name="${1:-}" d c in
  [ -n "$name" ] || { echo "speed.sh: count <command>" >&2; exit 64; }
  d="${SPEED_DIR:-$(cat "${TMPDIR:-/tmp}/bionic-speed-last" 2>/dev/null)}"
  [ -d "${d:-}/plain/snap" ] || sp_die "no copies built at '${d:-}'; run: bash tools/speed.sh build"
  sp_cmd "$name" "$d"; c="$d/$SP_COPY"; in="$(sp_input "$c" "$name")" || sp_die "no payload for $name"
  [ "$name" != dispatch ] || { "${SP_CMD[@]}"; return; }
  if [ "$name" = watch-kept ]; then sp_look "$c"; else sp_restore "$c" || sp_die "the snapshot of $c was not put back"; fi
  sp_traced "$c" "$name" "$in" "${SP_CMD[@]}"
  sp_restore "$c"
}

# sp_traced <copy> <label> <stdin> <command…> -> the command run once, every bash it starts tracing into one file, its
# program starts counted (a lower bound). Prints `starts=<n> rc=<exit> log_read=<bytes>` and the ten programs started most;
# log_read sums the `bytes` lines the whole reads of the log append to BIONIC_COUNT (reader_events, line_lines, _log_same).
sp_traced() {
  local c="$1" name="$2" in="$3" tr rc
  shift 3
  /usr/bin/grep -rhoE '^[[:space:]]*(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)' "$c/proj/hooks" "$c/proj/payload/scripts" \
    | sed -E 's/^[[:space:]]*(function[[:space:]]+)?//; s/[[:space:]]*\(\)$//' | sort -u > "$c/out/count-funcs"
  "$SP_BASH" -c 'compgen -b; compgen -k' > "$c/out/count-builtins"
  tr="$c/out/count-$name.trace"
  # Each record opens with a mark no traced word holds, so a line cut by the other side of a pipeline is no record.
  mkdir -p "$c/plugins"
  : > "$c/out/count-$name.bytes"
  ( exec 9> "$tr"; sp_env "$c" env BIONIC_COUNT="$c/out/count-$name.bytes" BIONIC_PLUGINS_DIR="$c/plugins" BIONIC_PRESSURE_RING="$c/pressure.ring" BIONIC_PROBE_FREE_MB=8192 \
      BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 \
      BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 PS4=$'\037 ;; ' BASH_XTRACEFD=9 SHELLOPTS=braceexpand:hashall:interactive-comments:xtrace \
      "$@" < "$in" > "$c/out/count-$name.out" 2> "$c/out/count-$name.err" ); rc=$?
  LC_ALL=C awk -v F="$c/out/count-funcs" -v B="$c/out/count-builtins" -v rc="$rc" -v K="$c/out/count-$name.bytes" '
    # a poll'"'"'s sleep is counted by the clock it waits on, not by the work, so it is no start here
    BEGIN { while ((getline x < F) > 0) skip[x] = 1; while ((getline x < B) > 0) skip[x] = 1; skip["sleep"] = 1 }
    {
      m = split($0, r, /\037+ ;; /)
      for (j = 2; j <= m; j++) {
        n = split(r[j], w, " ")
        for (i = 1; i <= n; i++) { if (w[i] !~ /^[A-Za-z_][A-Za-z0-9_]*(\[.*\])?\+?=/) break; if (index(w[i], "'"'"'")) { i = n + 1; break } }
        if (i > n) continue
        p = w[i]; gsub(/^'"'"'|'"'"'$/, "", p)
        if (p == "" || (p in skip) || p ~ /^[][(){}!<>0-9]/) continue
        sub(/.*\//, "", p); c[p]++; t++
      }
    }
    END { while ((getline x < K) > 0) { split(x, kv, " "); if (kv[1] == "bytes") lb += kv[3] }
      printf "starts=%d rc=%d log_read=%d\n", t, rc, lb; for (p in c) printf "%d %s\n", c[p], p | "sort -rn | head -10"; close("sort -rn | head -10") }' "$tr"
  echo "trace: $(wc -l < "$tr" | tr -d ' ') lines"
  rm -f "$tr"
}

# sp_startcost -> ms one program start costs here and now: /usr/bin/true in `x=$(...)`, the loop startcost.sh ran.
sp_startcost() {
  local n=300 i x t0 t1
  t0=$EPOCHREALTIME; for ((i = 0; i < n; i++)); do x=$(/usr/bin/true); done; t1=$EPOCHREALTIME
  awk -v n="$n" -v a="$t0" -v b="$t1" 'BEGIN { printf "%.3f", (b - a) * 1000 / n }'
}

# sp_parts [<rows> <short> <long> [<command>…]] -> one `parts` line per command at each length (rows 100, lines 1500
# and 11700, commands tick card resume sitrep check stop wall): the starts `count` finds, one start measured right after
# the timing, the starts' cost, the shell's own time (the whole, the middle of SPEED_RUNS runs, default 3, less that cost),
# and the bytes of the log the command's whole reads took. The copies are built under SPEED_DIR, else a new scratch folder.
sp_parts() {
  local rows="${1:-100}" short="${2:-1500}" long="${3:-11700}" base cmds ln dir cmd cnt tm starts lr wall st nl
  [ "$#" -ge 3 ] && shift 3 || shift "$#"
  cmds=("$@"); [ "${#cmds[@]}" -gt 0 ] || cmds=(tick card resume sitrep check stop wall)
  base="${SPEED_DIR:-}"; [ -n "$base" ] || base="$(mktemp -d "${TMPDIR:-/tmp}/speed.XXXXXX")" || sp_die "no scratch folder"
  mkdir -p "$base" && base="$(cd "$base" && pwd -P)" || sp_die "no folder $base"
  echo "parts head=$(git -C "$SP_ROOT" rev-parse --short=9 HEAD) rows=$rows runs=${SPEED_RUNS:-3} cores=$(sysctl -n hw.ncpu) start=$(date '+%H:%M:%S %Z') load-before=[$(sysctl -n vm.loadavg | tr -d '{}' | awk '{ $1 = $1; print }')]"
  for ln in "$short" "$long"; do
    dir="$base/l$ln"
    ( SPEED_DIR="$dir"; sp_build "$rows" "$ln" ) > "$base/build-$ln.log" 2>&1 || sp_die "the build at $ln lines failed: $(tail -1 "$base/build-$ln.log")"
    nl="$(awk 'END { print NR }' "$dir/plain/proj/$SP_REC_REL/run.log")"
    for cmd in "${cmds[@]}"; do
      cnt="$( ( SPEED_DIR="$dir"; sp_count "$cmd" ) 2>&1 )"; cnt="${cnt%%$'\n'*}"
      tm="$( ( SPEED_DIR="$dir"; sp_time "$cmd" "${SPEED_RUNS:-3}" ) 2>&1 | /usr/bin/grep '^median ')"
      st="$(sp_startcost)"
      starts="$(printf '%s\n' "$cnt" | sed -n 's/^starts=\([0-9]*\) .*/\1/p')"; lr="$(printf '%s\n' "$cnt" | sed -n 's/.* log_read=\([0-9]*\)$/\1/p')"
      wall="$(printf '%s\n' "$tm" | sed -n 's/.* median=\([0-9.]*\) .*/\1/p')"
      [ -n "$starts" ] && [ -n "$lr" ] && [ -n "$wall" ] || sp_die "$cmd at $ln lines gave no starts, log_read or wall: count=[$cnt] time=[$tm]"
      awk -v c="$cmd" -v r="$rows" -v nl="$nl" -v s="$starts" -v st="$st" -v w="$wall" -v lr="$lr" -v ld="$(sp_load1)" 'BEGIN {
        printf "parts cmd=%s rows=%d lines=%d starts=%d start_ms=%.2f starts_s=%.2f shell_s=%.2f wall_s=%.2f log_read=%d load1=%s\n", c, r, nl, s, st, s * st / 1000, w - s * st / 1000, w, lr, ld }'
    done
  done
  echo "parts end=$(date '+%H:%M:%S %Z') load-after=[$(sysctl -n vm.loadavg | tr -d '{}' | awk '{ $1 = $1; print }')] dir=$base"
}

[ "${BASH_SOURCE[0]}" = "$0" ] || return 0
case "${1:-}" in
  build) shift; sp_build "$@" ;;
  time) shift; sp_time "$@" ;;
  count) shift; sp_count "$@" ;;
  parts) shift; sp_parts "$@" ;;
  *) echo "speed.sh: build [<rows>] [<lines>] | time <command> [<runs>] | count <command> | parts [<rows> <short> <long> [<command>…]]" >&2; exit 64 ;;
esac
