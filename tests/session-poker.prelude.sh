# tests/session-poker.prelude.sh — the half of the session-poker suite every shard shares, sourced by
# session-poker.test.sh, -2, -3 and -4. Not a suite: it sits beside the shards so tests/lib/impact.sh answers an edit
# to it with these four suites through their `source` lines.
# It holds the sandbox, the machine pins, the fixture builders and each helper a later shard calls; never a repository
# one section builds and a later one reads, and never a path the impact map must see (POKER, S46_LIB and S31_STOP_HOOK
# are assigned by each shard before this file is sourced).

# Helpers are found beside this file wherever the suite stands; one that does not load stops the suite.
SP_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=/dev/null
declare -F seal_fixture >/dev/null 2>&1 || { [ -r "$SP_HERE/lib/seal-fixture.sh" ] && . "$SP_HERE/lib/seal-fixture.sh"; } \
  || { echo "session-poker.prelude.sh: cannot load $SP_HERE/lib/seal-fixture.sh" >&2; exit 1; }
[ -r "$SP_HERE/lib/duty-read.sh" ] && . "$SP_HERE/lib/duty-read.sh" \
  || { echo "session-poker.prelude.sh: cannot load $SP_HERE/lib/duty-read.sh" >&2; exit 1; }
[ -r "$SP_HERE/lib/maker-stop.sh" ] && . "$SP_HERE/lib/maker-stop.sh" \
  || { echo "session-poker.prelude.sh: cannot load $SP_HERE/lib/maker-stop.sh" >&2; exit 1; }
[ -r "$SP_HERE/lib/plan-fixture.sh" ] && . "$SP_HERE/lib/plan-fixture.sh" \
  || { echo "session-poker.prelude.sh: cannot load $SP_HERE/lib/plan-fixture.sh" >&2; exit 1; }
[ -r "$SP_HERE/lib/run-log.sh" ] && . "$SP_HERE/lib/run-log.sh" \
  || { echo "session-poker.prelude.sh: cannot load $SP_HERE/lib/run-log.sh" >&2; exit 1; }
# Under TMPDIR by name: macOS's bare `mktemp -d` ignores TMPDIR.
TMPROOT="$(sp_t="${TMPDIR:-/tmp}"; mktemp -d "${sp_t%/}/sp.XXXXXX")" && [ -n "$TMPROOT" ] && [ -d "$TMPROOT" ] \
  || { echo "session-poker.prelude.sh: no temporary folder under ${TMPDIR:-/tmp}" >&2; exit 1; }

# The loader's registry lane points at nothing: a run that reached the registry failed to find the library beside the
# script, and an empty directory makes that visible instead of reading this machine's install.
export BIONIC_PLUGINS_DIR="$TMPROOT/no-plugins"
mkdir -p "$BIONIC_PLUGINS_DIR"

# The machine is fixture data: the tick takes its fill width from `pressure_level`, so unpinned, a busy fleet would
# change a FILL. The pins are lib/resources.sh's BIONIC_PROBE_* seams plus a ring path under $TMPROOT. Cases that need
# a band override the two percentages and take a ring of their own (`poke_rung`).
export BIONIC_PRESSURE_RING="$TMPROOT/pressure.ring"
export BIONIC_PROBE_FREE_MB=8192
export BIONIC_PROBE_LOAD_1M=1.0
export BIONIC_PROBE_FREE_PCT=60
export BIONIC_PROBE_SWAP_PCT=0
# The gate is fixture data too: 8 cores, 30% used, load 1.0, one run on record at 0.1 core. §11 plants its own per case.
export BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
SP_GATE_DIR="$TMPROOT/gate"
export BIONIC_GATE_DIR="$SP_GATE_DIR"
mkdir -p "$SP_GATE_DIR/requests" "$SP_GATE_DIR/cost"
printf '5:0.1:30:1000\n' > "$SP_GATE_DIR/cost/fixture.test.sh"
# The share is fixture data: the gate reads ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/share (default 92); 80 is the
# value §11 is written against (8 cores x 0.80).
#
# A section that points CLAUDE_CONFIG_DIR at its own `fake_config_dir` restores it with `CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"`,
# never `unset`, which hands the read to this machine's share.
SP_CONFIG_DIR="$TMPROOT/config"
mkdir -p "$SP_CONFIG_DIR/bionic"
printf '80\n' > "$SP_CONFIG_DIR/bionic/share"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"

cleanup() { chmod -R u+rwX "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"; }
trap cleanup EXIT

SID="8a41c2e0-9b71-4f3a-8d6e-2c19f7b0e5aa"


make_repo() {  # <label> -> repo path, in a session that has ENGAGED bionic
  local r="$TMPROOT/$1"
  mkdir -p "$r/.bionic/tmp"
  ( cd "$r" && git init -q . 2>/dev/null )
# No path is answered until git agrees the repository is the one just made: a directory inside another repository
# would take the caller's commits.
  [ -d "$r" ] && [ "$(git -C "$r" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$r" && pwd -P)" ] \
    || maker_stop make_repo "no repository of its own at '$r'"
  engage "$r"
  printf '%s' "$r"
}

# `tick` and `adopt` decide nothing in a session that never engaged, so every fixture carries
# `.bionic/tmp/engaged-<sid>.state`; `disarm` must leave it in place. The binding record beside the seal is dropped
# (tests/lib/bound-marker.sh), or it would be believed over the empty marker.
engage()   { mkdir -p "$1/.bionic/tmp" && { ! declare -F bound_marker_unrecord >/dev/null || bound_marker_unrecord "$1" "$SID"; } && : > "$1/.bionic/tmp/engaged-$SID.state"; }
unengage() { rm -f "$1/.bionic/tmp/engaged-$SID.state"; }

roster_of() { printf '%s/.bionic/tmp/roster-%s.state' "$1" "${2:-$SID}"; }

iso_ago() {
  date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ
}

backdate() {
  local ts
  ts="$(date -v-"$2"S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-$2 seconds" +%Y%m%d%H%M.%S)"
  touch -t "$ts" "$1"
}

new_roster() {
  roster_header > "$(roster_of "$1")"
}

mkrow() {
  local status=confirmed session="$SID" name=agent agent_id=a000 launched_at=""
  local deliverable="" duration="" progress="" claims="" cadence="" waiver=""
  local subagent_type=implementor
  local tool_use_id=toolu_x source=declared kv
# `plan=`, the instrument fields, the done marker and the landing keys are opt-in: a roster written before a writer
# added a key carries none, `adopt` must answer for it, and key absent differs from key present and empty.
  local plan="" plan_set=no
  local files="" sallow="" ssrc="" instrument_set=no
  local rexec="" rexec_set=no
  local dmark="" dmark_set=no
  local -a landing=()
  for kv in "$@"; do
    case "$kv" in
      lands_red=*|red_evidence=*|row=*) landing+=("$kv") ;;
      re_executes=*) rexec="${kv#*=}"; rexec_set=yes ;;
      done=*)        dmark="${kv#*=}"; dmark_set=yes ;;
      plan=*)        plan="${kv#*=}"; plan_set=yes ;;
      status=*)      status="${kv#*=}" ;;
      session=*)     session="${kv#*=}" ;;
      agent_id=*)    agent_id="${kv#*=}" ;;
      subagent_type=*) subagent_type="${kv#*=}" ;;
      name=*)        name="${kv#*=}" ;;
      launched_at=*) launched_at="${kv#*=}" ;;
      deliverable=*) deliverable="${kv#*=}" ;;
      duration=*)    duration="${kv#*=}" ;;
      progress=*)    progress="${kv#*=}" ;;
      claims=*)      claims="${kv#*=}" ;;
      cadence=*)     cadence="${kv#*=}" ;;
      waiver=*)      waiver="${kv#*=}" ;;
      files=*)          files="${kv#*=}";  instrument_set=yes ;;
      suites_allowed=*) sallow="${kv#*=}"; instrument_set=yes ;;
      suites_source=*)  ssrc="${kv#*=}";   instrument_set=yes ;;
      *) printf 'mkrow: unknown key %s\n' "$kv" >&2; return 1 ;;
    esac
  done
  [ -n "$launched_at" ] || launched_at="$(iso_ago 60)"
# The row itself comes from `roster_row` (tests/lib/roster-row.sh); only this file's defaults and the `plan=` opt-in stay.
  local emit=roster_row_fixture
  [ "$plan_set" = yes ] || emit=roster_row_no_plan
  local -a instrument
  if [ "$instrument_set" = yes ]; then
    instrument=("files=$files" "suites_allowed=$sallow" "suites_source=$ssrc")
  fi
  [ "$rexec_set" = yes ] && instrument+=("re_executes=$rexec")
  [ "$dmark_set" = yes ] && instrument+=("done=$dmark")
  "$emit" \
    "status=$status" "session=$session" "name=$name" "agent_id=$agent_id" \
    "launched_at=$launched_at" "subagent_type=$subagent_type" model=opus \
    "deliverable=$deliverable" "source=$source" "duration=$duration" \
    "progress=$progress" "claims=$claims" "cadence=$cadence" absent= \
    "waiver=$waiver" ${instrument[@]+"${instrument[@]}"} \
    "tool_use_id=$tool_use_id" "plan=$plan" ${landing[@]+"${landing[@]}"}
}

add_row() {
  local repo="$1"; shift
  mkrow "$@" >> "$(roster_of "$repo")"
}

# MET needs a completion signal after the launch: a row meant to read MET gets a Done marker, written now beside the deliverable.
said() {  # <dir> <name> -> the `done=<path>` argument, the marker written
  : > "$1/$2.done"
  printf 'done=%s/%s.done' "$1" "$2"
}

# The ack is planted through the real verb, never a hand-written ledger line. The sweeper is resolved as a sibling of
# the script under test, so a mutated poker copy still acks through the shipped one.
SWEEPER_FOR_ACK="$(cd "$(dirname "$POKER")" && pwd)/session-sweeper.sh"
ack_rows() {
  local repo="$1"; shift
  ( cd "$repo" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER_FOR_ACK" ack "$@" ) \
    >/dev/null 2>&1
}

# DISARM needs the run to say it is delivered (its step 9 event carrying `delivered=`): `open == 0` is also a live wave
# between two batches.
delivered_plan() {
  local p; p="$(sp_plan_at_step "$1" 9)"
  printf 'run/v1|ev=step|n=9|delivered=bionic 9.9.9; report: record/fixture/close-out.md|at=2026-10-04T00:30:00Z\n' >> "$(plan_fixture_log "$p")" || return
  seal_fixture "$p" "$(plan_fixture_log "$p")"
}

marker_of() { printf '%s/.bionic/tmp/engaged-%s.state' "$1" "${2:-$SID}"; }

# The bound fixture, in hooks/engage.sh's two-line shape, written directly so §17 and §18 describe a session that
# arrived already bound.
bind_marker() {
  bound_marker "$1" "${3:-$SID}" "$2"
}


# A tick over the same facts as the last prints one `unchanged` line; `arm` forgets that digest.
digest_of() { printf '%s/.bionic/tmp/tick-digest-%s.state' "$1" "${2:-$SID}"; }
forget_digest() { rm -f "$(digest_of "$1")"; }

# A DISARM fixture describes a session bound before its run delivered, so the record that dates the delivery
# (`run_dated_by`) is backdated; nothing sleeps.
bound_ago() {
  local f
  for f in "$(marker_of "$1")" "$(bash -c '. "$1/run.sh" && . "$1/seal.sh" && seal_binding_warm "$2" && _seal_binding_place "$2" "$3" && printf %s "$_SB_FILE"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1" "$SID" 2>/dev/null)"; do
    [ -f "$f" ] && backdate "$f" "${2:-3600}"
  done
  return 0
}


POKE_BOUND=20
# An unbound session gets the advisory and no run: `poke_bind` binds the empty marker to the root's open run for the
# drive; POKE_UNBOUND=1 keeps it unbound (§18c).
poke_bind() {  # <repo> -> binds an empty engaged marker to the root's open run, if there is one
  local m p; m="$(marker_of "$1")"
  [ -f "$m" ] && [ ! -L "$m" ] && [ ! -s "$m" ] || return 0
  p="$(bash -c '. "$1/run.sh" 2>/dev/null && active_run "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1" 2>/dev/null)" || p=""
  [ -n "$p" ] && bound_marker "$1" "$SID" "$p"
  return 0
}
poke() {  # <repo> <args...> -> sets OUT, RC; POKE_BASH names the interpreter (default: PATH's bash)
  local repo="$1"; shift
  case "${1:-}" in tick) [ "${POKE_UNBOUND:-0}" = 1 ] || poke_bind "$repo" ;; esac
  ( cd "$repo" && exec env CLAUDE_CODE_SESSION_ID="$SID" "${POKE_BASH:-bash}" "$POKER" "$@" ) \
    > "$TMPROOT/poke.out" 2>&1 &
  local p=$! i=0
  while kill -0 "$p" 2>/dev/null && [ "$i" -lt $(( POKE_BOUND * 10 )) ]; do
    sleep 0.1; i=$((i+1))
  done
  if kill -0 "$p" 2>/dev/null; then
    kill -9 "$p" 2>/dev/null; wait "$p" 2>/dev/null
    RC=124 # clock-wait: the bound is the watchdog on a verb that must return, not a wait for an event
    # A killed tick prints nothing (its output leaves from an exit trap), so say it here: a timeout, not missing text.
    printf 'poke: killed %s at the bound (POKE_BOUND=%s, RC=124)\n' "${1:-the poker}" "$POKE_BOUND" >&2
  else
    wait "$p" 2>/dev/null; RC=$?
  fi
  OUT="$(cat "$TMPROOT/poke.out")"
}
# said_as <shape> <repo> <words>... appends each word as a prompt to the session transcript under SAID_CFG, in the
# shape of tests/fixtures/transcript-move/<shape>.jsonl (`typed` or `sdk`), and stands the load record lib/said.sh asks.
# Each prompt is a message of its own: a fresh uuid, stamped SAID_AT when set, else the fixture's 10:05.
# SAID_CFG is a config of its own so other ticks never read it: run a verb that holds words as
# `CLAUDE_CONFIG_DIR="$SAID_CFG" poke …`.
SAID_CFG="$TMPROOT/said-cfg"; SAID_N=0
said_as() {
  local fx="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/$1.jsonl" d t
  d="$SAID_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$2")"
  mkdir -p "$d" "$2/.bionic/tmp"; [ -s "$d/$SID.jsonl" ] || cat "${fx%/*}/frame.jsonl" > "$d/$SID.jsonl"
  [ -f "$2/.bionic/tmp/loaded-$SID.state" ] || printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$2" > "$2/.bionic/tmp/loaded-$SID.state"
  for t in "${@:3}"; do SAID_N=$((SAID_N + 1))
    jq -c --arg t "$t" --arg u "$(printf '30000000-0000-4000-8000-%012d' "$SAID_N")" --arg at "${SAID_AT:-}" \
      '.message.content = $t | .uuid = $u | if $at != "" then .timestamp = $at else . end' "$fx" >> "$d/$SID.jsonl"; done
}

# ta_add <repo> <id> <step> <kind> <task> <agent> <deps> <size> <serves> <Files> [<reads>] [--born <b>] [--questions <q>]
#   -> OUT, RC; TA_PASTE=1 pastes the lines a short row's refusal prints and runs the verb again. The section gets a
#   cause: line and a `changes: ${TA_CHANGES:-none}` line, none at all when TA_CHANGES is `-`.
ta_add() {
  local repo="$1" b="" q="" p t; shift
  while [ $# -ge 2 ]; do case "${*: -2:1}" in --born) b="${*: -1}" ;; --questions) q="${*: -1}" ;; *) break ;; esac; set -- "${@:1:$(($# - 2))}"; done
  p="$(sed -n 's/^plan=//p' "$(marker_of "$repo")" 2>/dev/null)"; [ -f "$p" ] || { poke_bind "$repo"; p="$(sed -n 's/^plan=//p' "$(marker_of "$repo")")"; }
  t="$4"; case "$b" in '') ;; regression:*) t="$t · born: regression" ;; *) t="$t · born: review" ;; esac; [ -z "$q" ] || t="$t · questions: $q"
  ta_put "$p" "$(TA_V="$(printf '%s\t' "$1" "$2" "$3" "$t" "$5" "$6" "$7" "$8" "$9" "${10:-}")" awk '
    BEGIN { split("id step kind task agent deps size serves files reads", k, " "); split(ENVIRON["TA_V"], v, "\t"); for (i in k) val[k[i]] = v[i]; val["status"] = "pending" }
    /^## / { t = ($0 ~ /^## [Tt]asks/) } t && /^\| *id *\|/ { n = split($0, h, "|"); r = "|"
      for (c = 2; c < n; c++) { x = tolower(h[c]); gsub(/^ +| +$/, "", x); r = r " " (val[x] == "" ? "—" : val[x]) " |" }; print r; exit }' "$p")"
  case "$b" in regression:*) ;; *) awk -v id="$1" -v t="$4" -v c="cause: the defect it answers · belongs: lib · removes · removed by: the fix" -v g="${TA_CHANGES:-none}" '
    BEGIN { if (g != "-") c = c "\nchanges: " g }
    { print } /^## / && $2 == id && !d { print ""; print c; d = 1 } END { if (!d) printf "\n## %s — %s\n\n%s\n", id, t, c }' "$p" > "$p.c" && mv "$p.c" "$p" ;; esac
  cp "$p" "$TMPROOT/s42-before"; poke "$repo" task-add "$1" ${b:+--born "$b"}
  [ "${TA_PASTE:-}$RC" = 11 ] && [ "${OUT/ is short /}" != "$OUT" ] && { ta_put "$p" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^| T')"; poke "$repo" task-add "$1" ${b:+--born "$b"}; }; :
}
ta_put() {  # <plan> <Tasks lines> -> each line written over the row of its id, or after the table's last row
  TA_V="$2" awk 'BEGIN { n = split(ENVIRON["TA_V"], v, "\n"); for (i = 1; i <= n; i++) { split(v[i], c, "|"); k = c[2]; gsub(/ /, "", k); if (k != "") { row[k] = v[i]; o[++m] = k } } }
    /^## / { t = ($0 ~ /^## [Tt]asks/) } { L[NR] = $0 } t && /^\|/ { last = NR; split($0, c, "|"); k = c[2]; gsub(/ /, "", k); if (k in row) { L[NR] = row[k]; put[k] = 1 } }
    END { for (i = 1; i <= NR; i++) { print L[i]; if (i == last) for (j = 1; j <= m; j++) if (!(o[j] in put)) print row[o[j]] } }' "$1" > "$1.ta" && mv "$1.ta" "$1"
}

# `adopt` resolves the observe address through CLAUDE_CONFIG_DIR, so Section 8 builds its transcript under a fake one.
fake_config_dir() {  # <label> -> a CLAUDE_CONFIG_DIR with a projects/ tree
  local c="$TMPROOT/$1-config"
  mkdir -p "$c/projects/-fixture-project"
  printf '%s' "$c"
}

# A plan carrying both halves the scheduler reads: the frontmatter `parallel-budget:` line (byte-identical to Step 0's)
# and the task table, at a path the caller names and echoes back.
# The one `## Tasks` header every fixture plan carries: units.sh keys columns off it by name, and `units_ready`
# answers for one step (fixtures sit at `current: 4`).
SP_TASKS_HEADER='| id | step | kind | task | agent | deps | size | serves | Files | status |
|---|---|---|---|---|---|---|---|---|---|
'
# The ready set keys on the plan's `approved-by:` line, not on `current:`.
SP_APPROVED_LINE='approved-by: fixture 2026-10-04T00:00Z "approved"'

wave_plan_at() {  # <repo> <path under <docs-root>/plans> <budget or "-"> <table row>... -> the path
  local repo="$1" rel="$2" budget="$3"; shift 3
  local f="$repo/.bionic/docs/plans/$rel"
  mkdir -p "$(dirname "$f")"
  {
    printf -- '---\n'
    printf 'governing-skill: superpowers:writing-plans\n'
    [ "$budget" = "-" ] || printf 'parallel-budget: %s\n' "$budget"
    printf -- '---\n\n'
    printf '# fixture plan\n\n## SDLC State\n\ncurrent: 4\n%s\n\n- Step 4: in progress\n\n' "$SP_APPROVED_LINE"
    printf '## Tasks\n\n'
    printf '%s' "$SP_TASKS_HEADER"
    local row
    for row in "$@"; do printf '%s\n' "$row"; done
  } > "$f"
  sp_at15 "$f"
  touch "$f"
  printf '%s' "$f"
}

# The pressure knobs are exported for one invocation and unset after.
# plant_answer: any project directory of CLAUDE_CONFIG_DIR, file `<session-id>.jsonl`; the body is composed by
# tests/lib/live-answer.sh from the committed corpus, never hand-typed.
plant_answer() {  # <transcript file> <state: fresh|stale|none> <name[:status]>...
  local tr="$1" state="$2"; shift 2
  local body
  mkdir -p "$(dirname "$tr")"
  if [ "$state" = "none" ]; then
    printf '{"type":"user","timestamp":"2026-09-05T00:50:00.000Z","message":{"role":"user","content":"go"}}\n' \
      > "$tr"
    return 0
  fi
  body="$(live_answer_body "$@")"
  {
    jq -nc --arg ts "2026-09-05T00:50:00.000Z" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:"go"}}'
    jq -nc --arg ts "2026-09-05T00:51:00.000Z" \
      '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01S19LISTAGENTS",name:"ListAgents",input:{}}]}}'
    jq -nc --arg ts "2026-09-05T00:52:23.349Z" --arg b "$body" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01S19LISTAGENTS",content:$b}]}}'
    [ "$state" = "stale" ] && jq -nc --arg ts "2026-09-05T00:55:00.000Z" \
      '{type:"user",timestamp:$ts,message:{role:"user",content:"anything else?"}}'
  } > "$tr"
  return 0
}

poke_pressure() {
  local repo="$1" free="$2" load="$3"; shift 3
  BIONIC_PROBE_FREE_MB="$free" BIONIC_PROBE_LOAD_1M="$load" poke "$repo" "$@"
}

# sp_fact <plan> <line> appends a proof or waiver line (as proof_line / proof_waiver_line print) to the run's log as the
# event the verbs write for it, its instant the line's own.
sp_fact() {
  local l="$2" log; log="$(plan_fixture_log "$1")"; mkdir -p "${log%/*}" || return 1
  case "$l" in
    'proved: '*) printf '%s\n' "${l#proved: }" | awk '{ o = "run/v1|ev=proof"; for (i = 1; i <= NF; i++) if ($i ~ /^at=/) a = $i; else o = o "|" $i
      print o "|" a }' >> "$log" ;;
    'waived: '*) printf '%s\n' "$l" | sed -E 's/^waived: question=([^ ]*) head=([^ ]*) by (.*) ([0-9]{4}-[^ ]*Z) "(.*)"$/run\/v1|ev=waiver|question=\1|head=\2|by=\3|said=\5|at=\4/' >> "$log" ;;
    *) return 1 ;;
  esac || return
  seal_fixture "$1" "$log"
}

sp_plan_at_step() {  # <repo> <current> <row>... -> the plan path
  local repo="$1" current="$2"; shift 2
  local f="$repo/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" row
  mkdir -p "$(dirname "$f")"
  {
    printf -- '---\ngoverning-skill: superpowers:writing-plans\n'
    printf 'parallel-budget: writers=8 suites=2 worktrees=8 test_jobs=8 source=user\n'
    printf -- '---\n\n# fixture plan\n\n## SDLC State\n\ncurrent: %s\n%s\n\n' "$current" "$SP_APPROVED_LINE"
    printf -- '- Step %s: in progress\n\n' "$current"
    printf '## Tasks\n\n'
    printf '%s' "$SP_TASKS_HEADER"
    for row in "$@"; do printf '%s\n' "$row"; done
  } > "$f"
  sp_at15 "$f"
  touch "$f"
  printf '%s' "$f"
}

s20_ack() {
  local le; le="$1/.bionic/tmp/sweeper-${SID}.state"
  [ -f "$le" ] || printf '# bionic session sweeper ledger — schema sweeper-ledger/v1 — machine-local, safe to delete\n' > "$le"
  printf 'sweeper-ledger/v1|event=ack|at=%s|epoch=0|pid=1|session=%s|name=%s|by=patrol|reason=landed\n' \
    "$3" "$SID" "$2" >> "$le"
}

ack_ledger_of() { printf '%s/.bionic/tmp/sweeper-%s.state' "$1" "${2:-$SID}"; }

s30_row() {
  local repo="$1"; shift
  roster_row_fixture status=identified "session=$SID" name=w1 agent_id=aw1-3000000000000001 \
    "launched_at=$(iso_ago 600)" subagent_type=bionic:implementor source=declared \
    "deliverable=$repo/never-yet.md" duration="2 hours" \
    files=hooks/a.sh suites_allowed=a.test.sh suites_source=declared \
    teammate_id=w1@session-8a41c2e0 tool_use_id=toolu_w1 "$@" >> "$(roster_of "$repo")"
}
s30_last() { grep -F "|name=${2:-w1}|" "$(roster_of "$1")" | tail -1; }
s30_field() { printf '%s' "$1" | tr '|' '\n' | grep "^$2=" | head -1 | cut -d= -f2-; }

s31_transcript() {
  local repo="$1"; shift
  local tr="$repo/transcript.jsonl"
  : > "$tr"
  local t
  for t in "$@"; do
    jq -nc --arg x "$t" '{type:"user",isSidechain:false,userType:"external",
                          message:{role:"user",content:$x}}' >> "$tr"
  done
  printf '%s' "$tr"
}
s31_stop() {  # <repo> <transcript> -> sets S31_OUT, S31_RC
  S31_D="$1"
  S31_OUT="$(env CLAUDE_CODE_SESSION_ID="$SID" bash "$S31_STOP_HOOK" <<EOF 2>/dev/null
$(jq -nc --arg t "$2" --arg c "$1" --arg s "$SID" \
   '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"Stop",stop_hook_active:false}')
EOF
)"
  S31_RC=$?
}
# duty_channel is tests/lib/duty-read.sh's, loaded at the top of this file.
S31_D=""
s31_decision() { duty_channel "$S31_OUT"; }
s31_reason() { duty_reason "$S31_OUT" "$(duty_path "$S31_D" "$SID")"; }

s34_plan() {  # <repo> <current> [step-4 block body] -> the plan path; the session is bound to it
  local f; f="$(s34_page "$@")"
  sp_at15 "$f"
  bound_marker "$1" "$SID" "$f" >/dev/null 2>&1
  printf '%s' "$f"
}
# s34_page <repo> <current> [step-4 block body] -> the path of s34_plan's page as a builder writes it, before sp_at15
s34_page() {
  local repo="$1" cur="$2" block="${3:-}" f
  f="$repo/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  mkdir -p "$(dirname "$f")" "$repo/.bionic/docs/specs/epic-99-fixture"
  printf '# requirements\n' > "$repo/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"
  printf '# spec\n' > "$repo/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md"
  [ -n "$block" ] || block='  worktree: .worktrees/01-fixture
  base-sha: abc1234
  branch: wave/01-fixture'
  {
    printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 14\nintent: bugfix\n'
    printf 'epic: epic-99-fixture\nwave: wave-01-fixture\n'
    printf 'rigor: double\nscale: wave\nmulti_agent: true\nuse_worktree: true\nhas_ui: false\n'
    printf 'walk: exempt\ndeploy_target: n/a\n'
    printf 'parallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=user\n---\n\n'
    printf '# fixture wave\n\n## SDLC State\n\ncurrent: %s\n' "$cur"
    printf 'approved-by: fixture 2026-09-23T00:00Z "approved"\n\n'
    printf -- '- Step 1: requirements: specs/epic-99-fixture/wave-01-fixture.requirements.md\n'
    printf -- '- Step 2: spec: specs/epic-99-fixture/wave-01-fixture.spec.md\n'
    printf -- '- Step 3: plan: plans/epic-99-fixture/wave-01-fixture.plan.md\n'
    printf -- '- Step 4: opened\n%s\n' "$block"
    [ "$cur" = 5 ] && printf -- '- Step 5: (pending)\n'
    printf -- '- T1: landed at record/T1.md\n- T2: dispatched to w-T2\n- T5: pending dispatch — .worktrees/01-T5\n\n'
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | worktree | base | status |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|---|\n'
    printf '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |\n'
    printf '| T2 | 4 | build | the second build | implementor | — | 30 | REQ-1 | b.sh | 01-T2 | abc1234 | active |\n'
    printf '| T5 | 5 | verify | the floor | test-runner | T1, T2 | 30 | REQ-1 | — | — | — | pending |\n\n'
    printf '## Verification Matrix\n\n| AC | tier | status | evidence | auditor |\n|---|---|---|---|---|\n'
    printf '| AC-1.1 | T2 | pending | — | — |\n\nAC-1.1:\n  provenance: fixture\n  fails-when: the fixture is wrong\n'
  } > "$f"
  printf '%s' "$f"
}

# S34_GATE <repo> -> rc of the REAL commit gate on a main-root `git commit` in this session.
s34_gate() {
  local repo="$1" input
  input="$(jq -n --arg s "$SID" --arg cwd "$repo" '{session_id: $s, cwd: $cwd,
    hook_event_name: "PreToolUse", tool_name: "Bash",
    tool_input: {command: "git commit -m x"}, tool_use_id: "toolu_s34"}')"
  GATE_ERR="$( cd "$repo" && CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WALL_VERBOSE=1 \
    bash "${BIONIC_HOOKS_DIR}/bash-walls.sh" <<< "$input" 2>&1 >/dev/null )"
  GATE_RC=$?
}

s42_plan() {  # <repo> <current> [step-4 block body] -> the plan path; bound, committed
  local p; p="$(s34_plan "$1" "$2" "${3:-}")"
  ( cd "$1" && git add -f "$p" && git commit -qm plan ) >/dev/null 2>&1
  printf '%s' "$p"
}
s42_snap() {
  ( cd "$1" && git add -f "$2" && git commit -qm snap ) >/dev/null 2>&1
  cp "$2" "$TMPROOT/s42-before"
}
s42_unchanged() {
  expect_eq "$1 — refused (exit $2)" "$2" "$RC"
  expect_true "$1 — …and the plan is byte-identical (cmp)" cmp -s "$TMPROOT/s42-before" "$3"
}
# s42_builds_landed <plan> -> the fixture's active build row T2 landed, as T1 is, by its `published` event: a whole read
# is registered only once no build row is pending or active.
s42_builds_landed() { printf 'run/v1|ev=published|row=T2|at=2026-10-04T00:30:00Z\n' >> "$(plan_fixture_log "$1")" && seal_fixture "$1" "$(plan_fixture_log "$1")"; }

s47_plan() {  # <repo> <writers> <row>... -> the path; a reads table, approved, current: 4
  local repo="$1" writers="$2"; shift 2
  local f="$repo/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" row
  mkdir -p "$(dirname "$f")"
  {
    printf -- '---\ngoverning-skill: superpowers:writing-plans\n'
    printf 'parallel-budget: writers=%s suites=2 worktrees=8 test_jobs=8 source=user\n' "$writers"
    printf -- '---\n\n# fixture plan\n\n## SDLC State\n\ncurrent: 4\n%s\n\n- Step 4: in progress\n\n' "$SP_APPROVED_LINE"
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status | reads |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|\n'
    for row in "$@"; do printf '%s\n' "$row"; done
  } > "$f"
  sp_at15 "$f"
  touch "$f"
  printf '%s' "$f"
}
s47_lines() { printf '%s\n' "$OUT" | /usr/bin/grep "^poker: $1 " ; }

s46_last() {
  bash -c '. "$1" && proof_last "$2" "$3"' _ "$S46_LIB" "$1" "$2" 2>/dev/null
}
s46_proved() { bash -c '. "$1" && proof_lines "$2"' _ "$S46_LIB" "$1" 2>/dev/null; }

s48_row() {  # <plan> <id> -> the row's cells, `|`-joined and trimmed: id|…|status|reads
  awk -F'|' -v id="$2" '{ c = $2; gsub(/^[ \t]+|[ \t]+$/, "", c) } c == id {
    o = ""; for (i = 2; i < NF; i++) { v = $i; gsub(/^[ \t]+|[ \t]+$/, "", v); o = o (i > 2 ? "|" : "") v }
    print o; exit }' "$1"
}
s48_fill_has() {
  case " $(s47_lines FILL | sed 's/^poker: FILL //') " in *" $1 "*) printf yes ;; *) printf no ;; esac
}

SRP_ROW1="| T1 | 4 | build | waits on CI | implementor | ext:ci-rp | 15m | REQ-x | a.sh | pending |"
SRP_ROW2="| T2 | 4 | build | waits on CI too | implementor | ext:ci-rp | 15m | REQ-x | b.sh | pending |"

s57_commit() {
  mkdir -p "$1/$(dirname "$2")"; printf '%s\n' "$3" >> "$1/$2"
  ( cd "$1" && git add -f "$2" && git commit -qm "$3" ) >/dev/null 2>&1
  git -C "$1" rev-parse HEAD
}

vc_plan() {
  local repo="$1" f row; shift
  f="$repo/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  mkdir -p "$(dirname "$f")" "$repo/.bionic/docs/specs/epic-99-fixture" "$repo/.bionic/docs/record/wave-01-fixture"
  printf '# requirements\n' > "$repo/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"
  printf '# spec\n' > "$repo/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md"
  {
    printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 14\nintent: bugfix\n'
    printf 'rigor: single\nscale: task\nmulti_agent: true\nuse_worktree: true\nhas_ui: false\n'
    printf 'walk: exempt\ndeploy_target: n/a\n'
    printf 'parallel-budget: writers=3 suites=2 worktrees=8 test_jobs=8 source=user\n---\n\n'
    printf '# fixture task\n\n## SDLC State\n\ncurrent: 4\nworking-branch: main\n%s\n\n' "$SP_APPROVED_LINE"
    printf -- '- Step 1: requirements: specs/epic-99-fixture/wave-01-fixture.requirements.md\n'
    printf -- '- Step 2: spec: specs/epic-99-fixture/wave-01-fixture.spec.md\n'
    printf -- '- Step 3: plan: plans/epic-99-fixture/wave-01-fixture.plan.md\n'
    printf -- '- Step 4: opened\n  worktree: .worktrees/01-fixture\n  base-sha: abc1234\n  branch: main\n'
    printf -- '- T1: landed at record/T1.md\n- T2: dispatched to w-T2\n- T3: landed at record/T3.md\n\n'
    printf '## Tasks\n\n'
    printf '| id | step | kind | task | agent | deps | size | serves | Files | status | reads | artifact |\n'
    printf '|---|---|---|---|---|---|---|---|---|---|---|---|\n'
    for row in "$@"; do printf '%s\n' "$row"; done
    printf '\n## Verification Matrix\n\n| AC | tier | status | evidence | auditor |\n|---|---|---|---|---|\n'
    printf '| AC-1.1 | T2 | pending | — | — |\n\nAC-1.1:\n  provenance: fixture\n  fails-when: the fixture is wrong\n'
  } > "$f"
  bind_marker "$repo" "$f"
  ( cd "$repo" && git add -f "$f" && git commit -qm plan ) >/dev/null 2>&1
  printf '%s' "$f"
}
vc_15() { sp_at15 "$2"; ( cd "$1" && git add -f "$2" && git commit -qm at15 ) >/dev/null 2>&1; }  # <repo> <plan> -> the run at 15, committed

S59_REL=".bionic/docs/record/wave-01-fixture"

# s59_world <label> <state lines, @A @B @C for the three commits> <rows...> -> R59W, P59W, S59W_A/B/C: one plan, the
# rows in a reads table.
s59_world() {
  local lab="$1" st="$2"; shift 2
  R59W="$(make_repo "$lab")" || return 1; new_roster "$R59W"; ( cd "$R59W" && git commit -q --allow-empty -m init )
# A base the judge can hold: the Step-4 block names the init commit (facts_state judges only a plan whose base-sha is a commit).
  P59W="$(s34_page "$R59W" 4 "  worktree: .worktrees/01-fixture
  base-sha: $(git -C "$R59W" rev-parse --short=8 HEAD)
  branch: wave/01-fixture")"; bound_marker "$R59W" "$SID" "$P59W" >/dev/null 2>&1
# Each landing touches code (a.sh): the judge reads a commit that touches nothing as prose.
  ( cd "$R59W" && git worktree add -q -b wave/01-fixture "$R59W/.worktrees/01-fixture" \
    && for c in A B C; do printf '%s\n' "$c" >> "$R59W/.worktrees/01-fixture/a.sh" \
         && git -C "$R59W/.worktrees/01-fixture" add a.sh && git -C "$R59W/.worktrees/01-fixture" commit -q -m "landing $c"; done ) >/dev/null 2>&1
  S59W_A="$(git -C "$R59W/.worktrees/01-fixture" rev-parse HEAD~2 2>/dev/null)"
  S59W_B="$(git -C "$R59W/.worktrees/01-fixture" rev-parse HEAD~1 2>/dev/null)"
  S59W_C="$(git -C "$R59W/.worktrees/01-fixture" rev-parse HEAD 2>/dev/null)"
  st="${st//@A/$S59W_A}"; st="${st//@B/$S59W_B}"; st="${st//@C/$S59W_C}"
  printf '%s\n' "$@" | sp_q_rows > "$R59W.rows"
  awk -v rf="$R59W.rows" '
    /^\| id \| step \|/ { intab = 1
      print "| id | step | kind | task | agent | deps | size | serves | Files | worktree | base | status | reads |"
      print "|---|---|---|---|---|---|---|---|---|---|---|---|---|"
      while ((getline l < rf) > 0) print l
      next }
    intab && /^\|/ { next }
    { intab = 0; print }' "$P59W" > "$P59W.tmp" && mv "$P59W.tmp" "$P59W"
  sp_at15 "$P59W"; printf '%s\n' "$st" | while IFS= read -r l; do [ -z "$l" ] || sp_fact "$P59W" "$l"; done
  ( cd "$R59W" && git add -f "$P59W" && git commit -qm rows ) >/dev/null 2>&1
  rm -f "$R59W/.bionic/tmp/tick-digest-$SID.state"
}

# sp_q_rows -> stdin's Tasks rows with a reads cell last, each live read's questions (`live:head:<q>[+<q>]`) moved to
#   the task cell's ` · questions: <q>[,<q>]` tag, where task-add writes them on a nine-cell row at 15.
sp_q_rows() {
  awk -F'|' -v OFS='|' 'match($(NF - 1), /live:head:[a-z+]+/) { q = substr($(NF - 1), RSTART + 10, RLENGTH - 10); gsub(/\+/, ",", q)
    sub(/ +$/, "", $5); $5 = $5 " · questions: " q " " } { print }'
}

S59W_T5="| T5 | 5 | verify | the floor | test-runner | — | 30 | REQ-1 | — | — | — | pending |  |"

s59w_q() {
  printf '| %s | 6 | review | the read row | critic | — | 30 | REQ-1 | %s/%s.md | — | — | pending | approval:plan, live:head:%s |' "$1" "$S59_REL" "$1" "$2"
}

S60_T1="| T1 | 4 | build | landed before the whole read | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |  |"
S60_T7="| T7 | 4 | build | a fix | implementor | — | 30 | REQ-2 | b.sh | — | — | landed |  |"
S60_T8="| T8 | 4 | build | another fix | implementor | — | 30 | REQ-4, REQ-5 | c.sh | — | — | landed |  |"
s60_whole() {
  printf 'proved: kind=review head=%s at=2026-10-04T10:01:00Z evidence=record/wave-01-fixture/st-whole.md question=structure reader=w-rev result=pass scope=%s' "$1" "$2"
}
s60_world() {  # <label> <whole head @A|@C> <scope> -> R59W, P59W: §59's shape plus criteria under five requirements
  s59_world "$1" "$(s60_whole "$2" "$3")" "$S60_T1" "$S60_T7" "$S60_T8" "$(s59w_q T3 structure)" "$S59W_T5"
  printf '| REQ-%s | fixture | AC-%s | hermetic | `tests/a.test.sh` | the fixture is wrong |\n' 2 2.1 2 2.2 4 4.1 5 5.1 >> "$P59W"
  seal_fixture "$P59W"
  ( cd "$R59W" && git add -f "$P59W" && git commit -qm matrix ) >/dev/null 2>&1
  S60_INIT="$(git -C "$R59W" rev-parse "$S59W_A~1" 2>/dev/null)"
  S60_REC="$(run_log "$P59W")"; mkdir -p "${S60_REC%/*}"
}

s60_tick() { rm -f "$R59W/.bionic/tmp/tick-digest-$SID.state"; poke_pressure "$R59W" 8192 1.0 tick; }
