# tests/sitrep.prelude.sh — the world and the helpers sitrep.test.sh and sitrep-2.test.sh both call, sourced by each
# after tests/lib/assert.sh and its POKER. Not a suite.
. "$(dirname "$0")/lib/plan-fixture.sh" || { echo "sitrep.prelude.sh: cannot load tests/lib/plan-fixture.sh" >&2; exit 1; }
. "$(dirname "$0")/lib/seal-fixture.sh" || { echo "sitrep.prelude.sh: cannot load tests/lib/seal-fixture.sh" >&2; exit 1; }
TMPROOT="$(mktemp -d)"
cleanup() { chmod -R u+rwX "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"; }
trap cleanup EXIT

export BIONIC_PLUGINS_DIR="$TMPROOT/no-plugins"; mkdir -p "$BIONIC_PLUGINS_DIR"
export BIONIC_PRESSURE_RING="$TMPROOT/pressure.ring"
export BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_SWAP_PCT=0
export BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
export CLAUDE_CONFIG_DIR="$TMPROOT/config"; mkdir -p "$CLAUDE_CONFIG_DIR/bionic"; printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
export TZ=America/Los_Angeles

SID="5c1e7a2b-3d4f-4e8a-9b6c-1f2e3d4c5b6a"
SR_E0=1791280800      # 2026-10-06T10:00:00Z = 3:00 AM PDT
SR_NOW=1791324000     # 2026-10-06T22:00:00Z = 3:00 PM PDT
SR_C1="$(printf 'c%.0s' $(seq 40))"
SR_H="$(printf 'a%.0s' $(seq 40))"

# sr_world <label> <landing minutes for T1..T4, space-separated | none> -> SR_REPO, SR_PLAN, SR_REC (the run's log), SR_DIR, SR_GATE:
# seventeen Step 4 build rows, T1–T4 landed (30 min each), T5–T8 active, T9–T17 pending; T9 waits on T8, so the chain is T8→T9
# (150 min); T12 waits on approval:release and T17 on approval:merge; with `none` T1–T4 are pending too. The plan is approved at
# 10:00Z (SR_APPROVED=none leaves the event out) and declares `forecast: $SR_FORECAST` (48h unset; empty declares none); SR_EXTRA
# appends that many pending 30-minute rows, SR_SCALE declares `scale:`. Two gate requests are held by this shell.
sr_world() {
  local label="$1" mins="$2" r d p
  r="$TMPROOT/$label"; mkdir -p "$r/.bionic/tmp" "$r/.bionic/docs/plans/epic-01-fx"
  ( cd "$r" && git init -q . 2>/dev/null )
  d="$r/.bionic/docs/record/wave-02-fx"; mkdir -p "$d"
  p="$r/.bionic/docs/plans/epic-01-fx/wave-02-fx.plan.md"
  SR_REPO="$r"; SR_PLAN="$p"; SR_DIR="$d"; SR_REC="$d/run.log"; : > "$SR_REC"
  local st1=landed land=yes
  [ "$mins" = none ] && { st1=pending; land=no; }
  {
    printf -- '---\nwave: wave-02-fx\ncanonical_sdlc_version: 15\nrelease: 9.9.0\nworking-branch: wave/02-fx\nintegration-branch: main\n'
    [ -z "${SR_SCALE:-}" ] || printf 'scale: %s\n' "$SR_SCALE"
    [ -z "${SR_FORECAST-48h}" ] || printf 'forecast: %s\n' "${SR_FORECAST-48h}"
    [ -z "${SR_GOALS:-}" ] || printf '%s\n' "$SR_GOALS" | sed 's/^/goals: /'
    printf -- '---\n'
    printf '# fixture plan\n'
  } > "$p"
  [ "${SR_APPROVED-}" = none ] || sr_ev "ev=approval|key=step3|by=fixture|said=approved|at=2026-10-06T10:00:00Z"
  sr_ev "ev=step|n=4|at=2026-10-06T10:00:00Z"
  sr_stop t1 10:00:00 0 4 "" "" 0 "" 4
  local i at
  if [ "$land" = yes ]; then
    set -- $mins
    local readies="10:00:00 10:30:00 11:00:00 12:00:00" rd e
    i=1
    for rd in $readies; do
      e=$(( SR_E0 + $(sr_hms "$rd") + ${!i} * 60 ))
      at="$(sr_iso "$e")"
      sr_ev "ev=ready|row=T$i|name=w-T$i|commit=$SR_C1|branch=wt/02-T$i|tree=$r/.worktrees/02-T$i|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T${rd}Z"
      sr_ev "ev=verdict|row=T$i|commit=$SR_C1|suite=a.test.sh|result=green|log=/rec/T$i.log|at=$(sr_iso $((e - 60)))"
      sr_ev "ev=published|row=T$i|commit=$SR_C1|kind=queue|by=-|why=-|at=$at"
      i=$((i + 1))
    done
  fi
  for i in 5 6 7 8; do sr_ev "ev=dispatch|row=T$i|name=w-T$i|at=2026-10-06T10:00:00Z"; done
  sr_ev "ev=ready|row=T8|name=w-T8|commit=$SR_C1|branch=wt/02-T8|tree=$r/.worktrees/02-T8|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T13:00:00Z"
  sr_stop t2 16:00:00 4 0 "" "" 0 "" 0
  {
    printf '\n## Tasks\n\n'
    printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n'
    printf '|---|---|---|---|---|---|---|---|---|\n'
    sr_row T1 "Row one the thing (D1; AC-1.1). More words · complexity: standard" — 30 "$st1"
    sr_row T2 "Haiku 5.5 at high (REQ-8; AC-8.1) · complexity: standard" — 30 "$st1"
    sr_row T3 "Third row. A second sentence · complexity: standard" — 30 "$st1"
    sr_row T4 "Fourth · complexity: complex" — 30 "$st1"
    for i in 5 6 7; do sr_row "T$i" "Row $i body · complexity: standard" — 30 active; done
    sr_row T8 "The long one (D8) · complexity: complex" — 90 active
    sr_row T9 "Waits on the long one · complexity: standard" T8 60 pending
    for i in 10 11 13 14 15 16; do sr_row "T$i" "Row $i body · complexity: standard" — 30 pending; done
    sr_row T12 "Release-gated row · complexity: standard" approval:release 30 pending
    sr_row T17 "Merge-gated row · complexity: standard" approval:merge 30 pending
    i=18; while [ "$i" -le $((17 + ${SR_EXTRA:-0})) ]; do sr_row "T$i" "Row $i body · complexity: standard" — 30 pending; i=$((i + 1)); done
    printf '\n## Not Doing\n\n- nothing\n'
  } >> "$p"
  SR_GATE="$TMPROOT/gate-$label"; mkdir -p "$SR_GATE/requests" "$SR_GATE/cost"
  for i in 1 2; do
    printf 'key=a.test.sh\nkind=landing\nwho=%s:w-T%d\ntree=/elsewhere/project\nasked=%d\nholder=%s:\nadmitted=%d\npromise=5:0.1:30\n' \
      "$SID" "$((i + 4))" "$((SR_NOW - 600))" "$$" "$((SR_NOW - 590))" > "$SR_GATE/requests/$i"
  done
}
sr_iso() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }
sr_hms() { local h="${1%%:*}" r="${1#*:}"; printf '%d' $(( 10#$h * 3600 + 10#${r%%:*} * 60 + 10#${r#*:} - 36000 )); }
sr_seal() { [ -d "$SR_REPO/.git/bionic-seal" ] && seal_fixture "$1"; return 0; }
sr_ev() { printf 'run/v1|%s\n' "$1" >> "$SR_REC"; sr_seal "$SR_PLAN"; }
sr_stop() {
  sr_ev "ev=stop|session=$SID|turn=$1|current=4|state=ok|ceiling=|width=4|open=$3|free=$4|ready=$5|launched=$6|declined=|missed=$7|idle=$8|room=$9|at=2026-10-06T${2}Z"
}
sr_row() {
  local n="${1#T}"
  printf '| %s | 4 | build | %s | %s | %s | REQ-1 | lib/t%s.sh | — |\n' "$1" "$2" "$3" "$4" "$n"
}
sr_state() {
  case "$2" in
    landed) sr_ev "ev=published|row=$1|commit=$SR_C1|kind=queue|by=-|why=-|at=2026-10-06T21:00:00Z" ;;
    active) sr_ev "ev=cancel|of=published|row=$1|commit=$SR_C1|at=2026-10-06T21:00:00Z"
            sr_ev "ev=dispatch|row=$1|name=w-$1|at=2026-10-06T21:00:00Z" ;;
    pending) sr_ev "ev=cancel|of=dispatch|row=$1|name=w-$1|at=2026-10-06T21:00:00Z"
             sr_ev "ev=cancel|of=published|row=$1|commit=$SR_C1|at=2026-10-06T21:00:00Z" ;;
    dropped) sr_ev "ev=drop|row=$1|why=fixture|at=2026-10-06T21:00:00Z" ;;
  esac
}
sr_set() {
  [ "$2" != status ] || { sr_state "$1" "$3"; return; }
  awk -F'|' -v id=" $1 " -v k="$2" -v v=" ${3:-—} " 'BEGIN { OFS = "|"; c["kind"] = 4; c["deps"] = 6; c["size"] = 7; c["files"] = 9 }
    $2 == id && NF > 9 { i = c[k]; $i = v } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
}
sr_open() {
  sr_set "$1" kind "$2"; sr_set "$1" size "$3"; sr_set "$1" status "$4"; sr_set "$1" deps "${5:-—}"
}
SR_OWED_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/owed.sh"
sr_asks() { bash -c '. "$1" && owed_lines "$2" "$3"' _ "$SR_OWED_LIB" "$SR_PLAN" "$SR_REPO" 2>/dev/null; }
sr_log() { local p="${1:-$SR_PLAN}"; p="${p##*/}"; printf '%s/.bionic/docs/record/%s/run.log\n' "$SR_REPO" "${p%.plan.md}"; }
sr_ask_ev() { local f; f="$(sr_log "${2:-$SR_PLAN}")" && mkdir -p "${f%/*}" && printf 'run/v1|ev=ask|%s\n' "$1" >> "$f" && sr_seal "${2:-$SR_PLAN}"; }
sr_unask() { sed -i.was "/^run\/v1|ev=ask|key=$1|/d" "$(sr_log)"; sr_seal "$SR_PLAN"; }
sr_owed_sid() { printf 'run/v1|ev=ask|%s\n' "$1" >> "$SR_REPO/.bionic/tmp/owed-$2.state"; }
# sr_prev <minutes> [<scale>] -> a delivered plan beside this one, approved at 10:00Z the day before, whose T1 lands <minutes>
# later: the previous wave's ratio is <minutes> / 60. Its queue time is 1 minute, so a pace read from the queue would be 1/60.
sr_prev() {
  local p="$SR_REPO/.bionic/docs/plans/epic-01-fx/wave-40-prev.plan.md" d="$SR_REPO/.bionic/docs/record/wave-40-prev"
  local land=$((SR_E0 - 86400 + $1 * 60))
  mkdir -p "$d"
  {
    printf -- '---\nwave: wave-40-prev\ncanonical_sdlc_version: 15\nrelease: 9.8.0\n%s---\n# prev\n' "${2:+scale: $2$'\n'}"
    printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n'
    printf '|---|---|---|---|---|---|---|---|---|\n'
    printf '| T1 | 4 | build | Prev row · complexity: standard | — | 60 | REQ-1 | lib/p1.sh | — |\n'
  } > "$p"
  {
    printf 'run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-10-05T10:00:00Z\n'
    printf 'run/v1|ev=ready|row=T1|name=p-T1|commit=%s|branch=wt/01-T1|tree=%s/.worktrees/01-T1|suites=a.test.sh|debt=-|carrier=1:x|at=%s\n' "$SR_C1" "$SR_REPO" "$(sr_iso $((land - 60)))"
    printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=%s\n' "$SR_C1" "$(sr_iso "$land")"
    printf 'run/v1|ev=step|n=9|delivered=2026-10-05T20:00Z wave-40-prev 9.8.0 — closed by close-out.sh|at=2026-10-05T20:00:00Z\n'
  } > "$d/run.log"
}
sr_run() {
  ( cd "$SR_REPO" && exec env CLAUDE_CODE_SESSION_ID="${SR_SID:-$SID}" BIONIC_NOW_EPOCH="${SR_AT:-$SR_NOW}" BIONIC_GATE_DIR="$SR_GATE" \
      "${SR_BASH:-bash}" "$POKER" sitrep "$@" ) > "$TMPROOT/sr.out" 2> "$TMPROOT/sr.err"
  RC=$?
  OUT="$(cat "$TMPROOT/sr.out")"; ERR="$(cat "$TMPROOT/sr.err")"
}
sr_poke() { sr_poke_with "$POKER" "$@"; }
# sr_typed <prompt>... -> each a typed prompt of this session, stamped after every ask the suite opens, as a reply to one is.
sr_typed() {
  local t="$CLAUDE_CONFIG_DIR/projects/$(cd "$SR_REPO" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')/$SID.jsonl" w; mkdir -p "${t%/*}"; [ -f "$SR_REPO/.bionic/tmp/loaded-$SID.state" ] || : > "$SR_REPO/.bionic/tmp/loaded-$SID.state"
  for w; do jq -c --arg t "$w" '.message.content = $t | .timestamp = "2099-01-01T00:00:00.000Z"' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl" >> "$t"; done
}
sr_poke_with() {
  local pk="$1"; shift
  ( cd "$SR_REPO" && exec env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOW_EPOCH="${SR_AT:-$SR_NOW}" BIONIC_GATE_DIR="$SR_GATE" bash "$pk" "$@" )
}
sr_bind() {
  local p="${1:-$SR_PLAN}" s="${2:-$SID}"
  : > "$SR_REPO/.bionic/tmp/engaged-$s.state"
  ( cd "$SR_REPO" && git add -A >/dev/null 2>&1 && git -c user.email=t@t -c user.name=t commit -qm fixture >/dev/null 2>&1 )
  ( cd "$SR_REPO" && exec env CLAUDE_CODE_SESSION_ID="$s" BIONIC_NOW_EPOCH="${SR_AT:-$SR_NOW}" BIONIC_GATE_DIR="$SR_GATE" \
      bash "$POKER" bind "$p" ) >/dev/null 2>&1
}

sr_val() { printf '%s\n' "$OUT" | awk -v k="$1: " 'index($0, k) == 1 { print substr($0, length(k) + 1); exit }'; }
sr_lines() { printf '%s\n' "$OUT" | awk -v k="$1: " 'index($0, k) == 1'; }
sr_join() { tr '\n' '|' | sed 's/|$//'; }
# The field reader: a list line is `<kind>: <field>=<v> …` with its fields in a fixed order, a value running to the next
# ` <name>=` or the line's end; proved on a known line first.
SR_FIELDS_AWK='BEGIN { o["task"] = "id step state desc note"; o["ask"] = "key holds title raised blocks waits"
  o["review"] = "question scope result at open-findings record"; o["goal"] = "name status measure for"; o["step"] = "n name state tasks" }
function fv(line, f,   k, b, n, a, i, s, r, e) {
  k = line; sub(/: .*$/, "", k); b = " " substr(line, length(k) + 3)
  n = split(o[k], a, " ")
  for (i = 1; i <= n; i++) if (a[i] == f) {
    s = index(b, " " f "="); if (!s) return ""
    r = substr(b, s + length(f) + 2)
    if (i < n) { e = index(r, " " a[i + 1] "="); if (e) r = substr(r, 1, e - 1) }
    return r }
  return "" }'
sr_f() { printf '%s\n' "$1" | awk -v f="$2" "$SR_FIELDS_AWK"'{ print fv($0, f) }'; }
sr_task() { sr_lines task | /usr/bin/grep -E "^task: id=$1 " | head -1; }
sr_ask() { sr_lines ask | /usr/bin/grep -F "ask: key=$1 " | head -1; }
sr_tasks_f() { sr_lines task | while IFS= read -r l; do sr_f "$l" "$1"; done; }
sr_keys() { printf '%s\n' "$OUT" | tail -n +2 | awk -F': ' '$1 != p { print $1; p = $1 }' | sr_join; }
SR_HEAD="sheet/v1 — facts for the model; the user sees the card, never this sheet"
SR_ORDER="run.release|run.name|run.wave|run.now|run.step|run.project|run.started|run.last-landing|step|task|clock.now|clock.approved|clock.forecast|clock.elapsed|clock.elapsed-share|work.planned|work.added|work.dropped|work.landed|work.left|work.width|work.task-time|stops.since-approval|pace.time-used|pace.work-landed|close.chain|close.predicted|close.unscaled|close.waits-on-you|tests.suites-run|tests.suites-total|tests.whole-run|tests.cap|reviews|findings.open|waste.dropped|waste.runs-discarded|waste.ready-unstarted|waste.failed-commands|waste.waiting-on-you|run.so-far|goal|ask|notify|review"
sr_m() { sr_val "$1" | awk '{ i = index($0, " — "); print (i ? substr($0, 1, i - 1) : $0) }'; }
sr_d() { sr_val "$1" | awk '{ i = index($0, " — "); print (i ? substr($0, i + 5) : "") }'; }
sr_correct() { for k in tests.suites-run tests.whole-run reviews findings.open; do sr_m "$k"; done | sr_join; }
sr_waste() { for k in waste.dropped waste.runs-discarded waste.ready-unstarted; do sr_m "$k"; done | sr_join; }

# sr_sheet_world -> the world holding one of each fact: T7 red at head, T13 a review row in flight, T16 dropped, one discarded
# suite run, a 72-minute idle turn, a failing whole-review with one open S2 finding and a passing piece-review, three goals (met,
# not met, not measured), five asks of five kinds open beside one closed, and a decision put and not ruled.
SR_D_WAIT="Answered now or in an hour, nothing moves: no task waits on it."
sr_ledger_put() {
  sr_ev "ev=decision|entry=Δ0|d=$1|verb=put|by=orchestrator|title=$2|wait=$3|at=2026-10-06T20:30:00Z"
}
sr_close_ask() {
  ( cd "$SR_REPO" && OWED_ROOT="$SR_REPO" OWED_SID="$SID" OWED_PLAN="${2:-$SR_PLAN}" bash -c '. "$1" && owed_close "$2" fixture' _ "$SR_OWED_LIB" "$1" )
}
sr_reviews() {
  sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/auditor-evidence.md|question=evidence|reader=w-T20|result=fail|scope=whole|at=2026-10-06T20:00:00Z"
  sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/critic-adversarial.md|question=adversarial|reader=w-T21|result=pass|scope=piece|at=2026-10-06T20:05:00Z"
}
sr_sheet_world() {
  SR_GOALS="fast landings · one-file median under 15m (landing-report --rows)
tests · whole run under 45 min at the approved head (the Step-5 run log)
handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)" sr_world "$1" "6 6 12 12"
  sr_set T13 kind review; sr_state T13 active
  sr_ev "ev=drop|row=T16|why=fixture|at=2026-10-06T13:00:00Z"
  sr_ev "ev=verdict|row=T7|commit=$SR_C1|suite=a.test.sh|result=red|log=/rec/T7.log|at=2026-10-06T14:00:00Z"
  sr_ev "ev=verdict|row=T8|commit=$SR_C1|suite=a.test.sh|result=discarded|log=/rec/T8.log|at=2026-10-06T14:10:00Z"
  sr_stop t2 16:00:00 3 1 T9 "" 1 T9 1
  sr_stop t3 17:12:00 4 0 "" T9 0 "" 0
  printf 'reviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/t1.sh:3 the thing breaks\nshown: 1 bash tests/x.test.sh\n' "$SR_C1" "$SR_H" > "$SR_DIR/auditor-evidence.md"
  printf 'reviewed: %s..%s\nfindings: 0\n' "$SR_C1" "$SR_H" > "$SR_DIR/critic-adversarial.md"
  sr_reviews
  printf 'Gating: 9 passed, 0 failed\nWall: 3000s · work 9000s · width 4\n' > "$SR_DIR/regression-run-$SR_H.log"
  sr_ev "ev=proof|kind=regression|head=$SR_H|evidence=record/wave-02-fx/regression-run-$SR_H.log|at=2026-10-06T20:00:00Z"
  sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
  sr_ask_ev "key=waive:adversarial|sent=-|title=waiver: adversarial|at=2026-10-06T20:01:00Z"
  sr_ask_ev "key=row:AC-1.2|sent=-|title=ruling: row AC-1.2|at=2026-10-06T20:02:00Z"
  sr_ask_ev "key=ruling:r1|sent=-|title=ruling unread: F1|at=2026-10-06T20:03:00Z"
  sr_ask_ev "key=gate:abc|sent=-|title=gate act: merge|at=2026-10-06T20:04:00Z"
  sr_ask_ev "key=approve:merge|sent=-|title=approval: merge|at=2026-10-06T20:05:00Z"
  sr_close_ask approve:merge
  sr_ledger_put D21 "the gate the judge holds" "$SR_D_WAIT"
}

sr_launch() {
  printf 'roster-state/v1|status=intended|session=%s|name=w-%s|agent_id=|launched_at=2026-10-06T%sZ|plan=%s|row=%s\n' \
    "$SID" "$1" "$2" "$SR_PLAN" "$1" >> "$SR_REPO/.bionic/tmp/roster-$SID.state"
}
sr_put_page() {
  printf 'Release approval\n\n## Replay\n\nrelease-approval/v1|plan=%s|head=%s|at=%s|decisions=1\nrelease-approval/v1|dec=1|key=%s|default=-|other=-|pick=default|choices=waive/withhold|why=-\n' \
    "$SR_PLAN" "$SR_H" "$1" "$2" > "$SR_DIR/release-approval-$(printf '%s' "$1$2" | cksum | cut -c1-8).md"
}
sr_tick_world() {
  sr_world "$1" "$2"
  : > "$SR_REPO/.bionic/tmp/engaged-$SID.state"
  ( cd "$SR_REPO" && git add -A >/dev/null 2>&1 && git -c user.email=t@t -c user.name=t commit -qm fixture >/dev/null 2>&1 )
  sr_poke bind "$SR_PLAN" >/dev/null 2>&1
}
sr_tick() { sr_poke tick > "$TMPROOT/tick.out" 2> "$TMPROOT/tick.err"; RC=$?; OUT="$(cat "$TMPROOT/tick.out")"; }
