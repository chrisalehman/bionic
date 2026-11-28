#!/bin/bash
# tests/lib/speed.sh — THE TIMING PROTOCOL, ON A RUN THE GENERATOR WRITES
#
#     bash tests/lib/speed.sh build [<rows>] [<lines>]   the copies built under SPEED_DIR (default: a new scratch folder)
#     bash tests/lib/speed.sh time <command> [<runs>]     one command timed on its copy, the middle of <runs> (default 3)
#     bash tests/lib/speed.sh count <command>             the programs one run of it starts (sp_traced, below)
#
# THE COMMANDS a person waits on, each typed in the state it is typed in (cwd the copy's project):
#
#   resume       session-poker.sh resume <the handoff written on the copy>        plain
#   card         session-poker.sh release-approval --preview <plan>               plain
#   tick         session-poker.sh tick, the integrate row open                    plain
#   check        session-poker.sh current 6 --check (one checked advance)         plain
#   sitrep       session-poker.sh sitrep                                           plain
#   close        scripts/close-out.sh <plan> check                                plain
#   watch-cold   session-poker.sh tick --watch, the request open, no look kept    pr
#   watch-kept   the same, with the look the passes before it kept                pr
#   ready        spawn-worktree.sh ready --within 1 from the timing row's tree, up to its suites      ready
#                (a run that prints neither a `waiting:` line nor QUEUED did not stop before them, and is void)
#
# THE HOOKS with a registered limit, each fed on the plain copy the payload the host hands it (sp_hook): wall (the
# commit wall), stop, recorder, ruling, guard, engage, opening, permission, session-start; and dispatch, the ready
# copy's one launch through the dispatch wall, counted as its build makes it.
#
# `time` and `count` read the copies at SPEED_DIR, or else the folder the last `build` under this TMPDIR named.
#
# THE COPIES. `build` makes one checkout of this repository's HEAD (a clone that shares its objects), and in it the
# run tests/lib/fixture-run.sh writes, of <rows> rows (100) and about <lines> lines (5850): the plain copy, at Step 8
# with the integrate row open. The pr copy is the plain one with the run's pull request recorded before its binding,
# an origin of its own whose main is the run's base (so the merge reads unmerged) and a stand-in `gh` that answers
# OPEN. The ready copy is the plain one cut at its last line of Step 7, with a timing row written into the plan,
# started, launched through the dispatch wall and one commit made in its tree. Each copy is bound by the bind verb,
# and the plain one carries a handoff written by the handoff verb; then each is snapshotted.
#
# THE RULES, as the protocol has kept them: no verb runs against the live project, its state or its log; every run
# has the environment scrubbed (CLAUDE_PROJECT_DIR, CLAUDE_PLUGIN_ROOT, CLAUDE_PLUGIN_DATA unset), a TMPDIR, a gate
# store and a config folder of the copy's own; every run starts from the snapshot (the record, the handoffs, the
# state folder, the plan and the seal put back, TMPDIR emptied), one run at a time; before each the one-minute load
# average is waited on (polling every 10 s, at most SPEED_LOAD_WAIT seconds, 600 by default) until it is under half the cores, and a run is quiet
# when it was under half before and half plus one after. Each run appends one line to <copy>/out/timings.log: the
# label, the head, whether the tree is clean, the exit, the wall in seconds, the local start, the loads before and
# after, the suites running at each end, the log's and the plan's sums before and after, the print's size and quiet=.
# Three runs end in a `median` line. The print is kept in <copy>/out/<label>.out and .err.
#
# NOTHING OUTSIDE THE CHECKOUT IS READ: the run is generated, not copied, so a fresh clone builds it
# (tests/speed-ceiling.test.sh §FRESH-CLONE).
#
# EXITS. 0 done; 1 a step failed (named on stderr); 64 a usage fault.

set -u
# The clock is bash 5's (EPOCHREALTIME), so a run started by an older bash starts again under bash 5.
if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "${BASH_VERSINFO[0]}" -lt 5 ] && [ -x /opt/homebrew/bin/bash ]; then exec /opt/homebrew/bin/bash "$0" "$@"; fi
SP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
SP_BASH="${SPEED_BASH:-/opt/homebrew/bin/bash}"; [ -x "$SP_BASH" ] || SP_BASH="$(command -v bash)"
SP_SID=f1x7c0de-0000-4000-8000-00000000a001
SP_PLAN_REL=.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md
SP_REC_REL=.bionic/docs/record/wave-01-fx
. "$SP_ROOT/tests/lib/fixture-run.sh"

sp_die() { echo "speed.sh: $*" >&2; exit 1; }

# sp_env <copy> <command…> -> the command under the scrubbed environment of <copy>, cwd its project
sp_env() {
  local d="$1"; shift
  ( cd "$d/proj" && exec env -u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR \
      -u BIONIC_HOOKS_DIR PATH="$d/bin:$(dirname "$SP_BASH"):$PATH" TMPDIR="$d/tmpdir/" CLAUDE_CODE_SESSION_ID="$SP_SID" \
      CLAUDE_CONFIG_DIR="$d/config" BIONIC_GATE_DIR="$d/gate" "$@" )
}

# sp_snap <copy> -> the state every run is put back to: the record, the handoffs, the state folder, the plan, the seal
sp_snap() {
  local d="$1" p="$1/proj"
  rm -rf "$d/snap" && mkdir -p "$d/snap/handoffs" || return 1
  cp -R "$p/$SP_REC_REL" "$d/snap/rec" && cp -R "$p/.bionic/tmp" "$d/snap/tmp" && cp "$p/$SP_PLAN_REL" "$d/snap/plan" || return 1
  [ ! -d "$p/.bionic/docs/record/handoffs" ] || cp -R "$p/.bionic/docs/record/handoffs/." "$d/snap/handoffs/" || return 1
  [ ! -d "$p/.git/bionic-seal" ] || cp -R "$p/.git/bionic-seal" "$d/snap/seal"
}
sp_restore() {  # <copy> -> its snapshot put back, TMPDIR and the gate store emptied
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

# sp_bind <copy> -> the session engaged and bound to the copy's run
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
  # The pr and ready copies start as the plain one before its binding.
  cp -R "$d/plain" "$d/pr" && cp -R "$d/plain" "$d/ready" || sp_die "the copies were not made"
  sp_bind "$d/plain"
  printf 'Summary\n- A timing copy of a generated run, written so that resume has a handoff to read.\nGoal\n- Time resume.\nState\n- Nothing here is real work.\nNext\n- Resume the copy.\n' \
    | sp_env "$d/plain" "$SP_BASH" hooks/session-poker.sh handoff 'timing copy' > "$d/plain/out/handoff.out" 2>&1 || sp_die "no handoff was written"
  sp_snap "$d/plain" || sp_die "no snapshot of the plain copy"
  # pr: the request recorded through its writer, an origin holding only the base, a stand-in host.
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

# sp_ready_setup <copy> -> the run cut at its last line of Step 7, a timing row written by a person into the plan, its
# start, the watch at rest, its launch through the dispatch wall, one commit in its tree; then the snapshot.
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
  # The launch is made once, so its count is taken as it is made and kept for `count dispatch`.
  sp_traced "$d" dispatch "$d/dispatch.json" "$SP_BASH" hooks/dispatch-preflight.sh > "$d/out/count-dispatch.kept"
  /usr/bin/grep -q "|name=T$n|" "$p/.bionic/tmp/roster-$SP_SID.state" || { echo "speed.sh: the dispatch wall wrote no launch line" >&2; return 1; }
  ln -s "$p/.worktrees/01-T$n" "$d/tree" 2>/dev/null || ln -s "$(ls -d "$p"/.worktrees/*T$n 2>/dev/null | head -1)" "$d/tree" || return 1
  echo "timing copy line" >> "$d/tree/README.md"
  git -C "$d/tree" -c user.name='Timing Copy' -c user.email=timing@example.invalid commit -qam "T$n: one line of README.md" || return 1
  sp_snap "$d" && git -C "$d/tree" rev-parse HEAD > "$d/snap/tree-head"
}

# sp_cmd <command> <copy> -> SP_CMD, the command's words; SP_COPY its copy's name; SP_IN, for a hook, the jq of its
# payload's own fields, which sp_input completes with the bound session and the copy's project ($cwd)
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

sp_hook() {  # <hook> -> its script, then the jq of its payload, as the host hands it on the plain copy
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

sp_input() {  # <copy> <label> -> the path of the command's stdin: a hook's payload from the bound session, or /dev/null
  [ -n "$SP_IN" ] || { echo /dev/null; return 0; }
  jq -n --arg s "$SP_SID" --arg cwd "$1/proj" "{session_id:\$s, cwd:\$cwd} + $SP_IN" > "$1/out/$2.json" && echo "$1/out/$2.json"
}

sp_load1() { sysctl -n vm.loadavg 2>/dev/null | awk '{ print $2 }'; }   # -> the one-minute load average

# sp_timeit <copy> <label> <stdin> <command…> -> one timed run, its line appended to <copy>/out/timings.log and printed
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
  echo "label=$lb head=$(git -C "$d/proj" rev-parse --short=9 HEAD) dirty=$(git -C "$d/proj" status --porcelain | awk 'END { print NR }') rc=$rc wall=$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", b - a }') start=$(date -r "${t0%.*}" '+%H:%M:%S %Z') waited-for-load=$((n * 10))s load-before=[$ldb] load-after=[$lda] suites=$sb,$sa log-before=$cb log-after=$(cksum < "$d/proj/$SP_REC_REL/run.log" | tr ' ' ':') plan-before=$pb plan-after=$(cksum < "$d/proj/$SP_PLAN_REL" | tr ' ' ':') out-bytes=$(wc -c < "$d/out/$lb.out" | tr -d ' ') quiet=$q" \
    | tee -a "$d/out/timings.log"
}

# sp_look <copy> -> the copy put back and its look kept by the passes before the measured one: a new watcher's first
# pass moves the log, its second keeps it. SP_CMD then reads that look.
sp_look() {
  sp_restore "$1" && : > "$1/look" || sp_die "no look file"
  sp_env "$1" env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}" > /dev/null 2>&1
  sp_env "$1" env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}" > /dev/null 2>&1
  SP_CMD=(env BIONIC_WATCH_LOOK="$1/look" "${SP_CMD[@]}")
}

sp_time() {
  local name="${1:-}" runs="${2:-3}" d c in=/dev/null look="" i=1 line med
  [ -n "$name" ] || { echo "speed.sh: time <command> [<runs>]" >&2; exit 64; }
  d="${SPEED_DIR:-$(cat "${TMPDIR:-/tmp}/bionic-speed-last" 2>/dev/null)}"
  [ -d "${d:-}/plain/snap" ] || sp_die "no copies built at '${d:-}'; run: bash tests/lib/speed.sh build"
  sp_cmd "$name" "$d"; c="$d/$SP_COPY"; in="$(sp_input "$c" "$name")" || sp_die "no payload for $name"
  [ "$name" != dispatch ] || sp_die "the launch is made once, by the build; its count is kept, and it has no time"
  [ "$name" != watch-kept ] || { sp_look "$c"; look="$c/look"; }
  while [ "$i" -le "$runs" ]; do
    [ -n "$look" ] || sp_restore "$c" || sp_die "the snapshot of $c was not put back"
    line="$(sp_timeit "$c" "$name-$i" "$in" "${SP_CMD[@]}")"; printf '%s\n' "$line"
    [ "$name" != ready ] || cat "$c/out/$name-$i.out" "$c/out/$name-$i.err" | /usr/bin/grep -q -e '^waiting: ' -e 'QUEUED' \
      || echo "speed.sh: $name-$i printed no 'waiting:' or QUEUED line, so it did not stop before its suites; the run is void"
    i=$((i + 1))
  done
  sp_restore "$c"
  med="$(tail -n "$runs" "$c/out/timings.log" | sed 's/.* wall=\([0-9.]*\) .*/\1/' | sort -n | sed -n "$(( (runs + 1) / 2 ))p")"
  echo "median name=$name runs=$runs walls=[$(tail -n "$runs" "$c/out/timings.log" | sed 's/.* wall=\([0-9.]*\) .*/\1/' | paste -sd' ' -)] median=$med quiet-runs=$(tail -n "$runs" "$c/out/timings.log" | /usr/bin/grep -c 'quiet=yes')" \
    | tee -a "$c/out/timings.log"
}

# sp_count <command> -> the programs one run of the command starts, from its snapshot (sp_traced). The launch through
# the dispatch wall prints the count its build kept.
sp_count() {
  local name="${1:-}" d c in
  [ -n "$name" ] || { echo "speed.sh: count <command>" >&2; exit 64; }
  d="${SPEED_DIR:-$(cat "${TMPDIR:-/tmp}/bionic-speed-last" 2>/dev/null)}"
  [ -d "${d:-}/plain/snap" ] || sp_die "no copies built at '${d:-}'; run: bash tests/lib/speed.sh build"
  sp_cmd "$name" "$d"; c="$d/$SP_COPY"; in="$(sp_input "$c" "$name")" || sp_die "no payload for $name"
  [ "$name" != dispatch ] || { "${SP_CMD[@]}"; return; }
  if [ "$name" = watch-kept ]; then sp_look "$c"; else sp_restore "$c" || sp_die "the snapshot of $c was not put back"; fi
  sp_traced "$c" "$name" "$in" "${SP_CMD[@]}"
  sp_restore "$c"
}

# sp_traced <copy> <label> <stdin> <command…> -> the command run once with every bash it starts tracing into one file,
# and its program starts counted: a command word that is no builtin, keyword or function of the copy's hooks and
# scripts. A lower bound: what a program starts itself (git's children, awk's system()) is no shell's word. Prints
# `starts=<n> rc=<exit>` and the ten programs started most, then the trace's size.
sp_traced() {
  local c="$1" name="$2" in="$3" tr rc
  shift 3
  /usr/bin/grep -rhoE '^[[:space:]]*(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)' "$c/proj/hooks" "$c/proj/payload/scripts" \
    | sed -E 's/^[[:space:]]*(function[[:space:]]+)?//; s/[[:space:]]*\(\)$//' | sort -u > "$c/out/count-funcs"
  "$SP_BASH" -c 'compgen -b; compgen -k' > "$c/out/count-builtins"
  tr="$c/out/count-$name.trace"
  # A pipeline's two sides trace at once, and a line longer than one write is cut by the other side's line. Each
  # record opens with a mark no traced word holds, so a record is found wherever it starts, and a cut line's rest,
  # before any mark, is no record.
  # A count reads no machine state: no installed plugin, and the resource probes answer as a quiet machine.
  mkdir -p "$c/plugins"
  ( exec 9> "$tr"; sp_env "$c" env BIONIC_PLUGINS_DIR="$c/plugins" BIONIC_PRESSURE_RING="$c/pressure.ring" BIONIC_PROBE_FREE_MB=8192 \
      BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 \
      BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 PS4=$'\037 ;; ' BASH_XTRACEFD=9 SHELLOPTS=braceexpand:hashall:interactive-comments:xtrace \
      "$@" < "$in" > "$c/out/count-$name.out" 2> "$c/out/count-$name.err" ); rc=$?
  LC_ALL=C awk -v F="$c/out/count-funcs" -v B="$c/out/count-builtins" -v rc="$rc" '
    # a poll'"'"'s sleep is counted by the clock it waits on, not by the work, so it is no start here
    BEGIN { while ((getline x < F) > 0) skip[x] = 1; while ((getline x < B) > 0) skip[x] = 1; skip["sleep"] = 1 }
    {
      m = split($0, r, /\037+ ;; /)
      for (j = 2; j <= m; j++) {
        n = split(r[j], w, " ")
        # an assignment ends at its quoted value: xtrace quotes a value with blanks, so what follows is its words
        for (i = 1; i <= n; i++) { if (w[i] !~ /^[A-Za-z_][A-Za-z0-9_]*(\[.*\])?\+?=/) break; if (index(w[i], "'"'"'")) { i = n + 1; break } }
        if (i > n) continue
        p = w[i]; gsub(/^'"'"'|'"'"'$/, "", p)
        if (p == "" || (p in skip) || p ~ /^[][(){}!<>0-9]/) continue
        sub(/.*\//, "", p); c[p]++; t++
      }
    }
    END { printf "starts=%d rc=%d\n", t, rc; for (p in c) printf "%d %s\n", c[p], p | "sort -rn | head -10"; close("sort -rn | head -10") }' "$tr"
  echo "trace: $(wc -l < "$tr" | tr -d ' ') lines"
  rm -f "$tr"
}

[ "${BASH_SOURCE[0]}" = "$0" ] || return 0
case "${1:-}" in
  build) shift; sp_build "$@" ;;
  time) shift; sp_time "$@" ;;
  count) shift; sp_count "$@" ;;
  *) echo "speed.sh: build [<rows>] [<lines>] | time <command> [<runs>] | count <command>" >&2; exit 64 ;;
esac
