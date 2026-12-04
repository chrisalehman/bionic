#!/bin/bash
# hooks/session-start.sh — SessionStart: what a previous conversation left here (open roster rows,
# predecessor watches, `.bionic` links outside the main root, the three session-id channels), printed
# only when there is some, after the decision line. Writes the load record and runs one bounded
# sweep. Fails open: every path exits 0.

set -u

BIONIC_LIB_WANT="context.sh root.sh session.sh patrol.sh run.sh roster.sh binding.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi

[ -n "$BIONIC_LIB" ] || loader_fail_open "session-start"
SS_STANDING='bionic: any decision or choice between approaches you put to the user goes through the bionic:decision skill — invoke it.'
if [ -t 0 ]; then BIONIC_INPUT=""; else BIONIC_INPUT="$(cat)"; fi
# _ss_tree <dir>... -> 0 when a `.bionic`, or a linked worktree's `.git` file that may lead to one, lies at or above one.
_ss_tree() {
  local p
  for p in "$@"; do
    case "$p" in /*) ;; *) continue ;; esac
    while [ -n "$p" ]; do { [ -e "$p/.bionic" ] || [ -f "$p/.git" ]; } && return 0; p="${p%/*}"; done
  done
  return 1
}
_ss_re='"cwd"[[:space:]]*:[[:space:]]*"([^"]+)"'; _ss_cwd=""; [[ $BIONIC_INPUT =~ $_ss_re ]] && _ss_cwd="${BASH_REMATCH[1]}"
# A tree with no bionic in it has no run to announce: the standing line alone, before any library loads.
_ss_tree "${CLAUDE_PROJECT_DIR:-}" "$_ss_cwd" "$PWD" || { printf '%s\n' "$SS_STANDING"; exit 0; }
. "$BIONIC_LIB/context.sh"  || exit 0
. "$BIONIC_LIB/root.sh"     || exit 0
. "$BIONIC_LIB/session.sh"  || exit 0
. "$BIONIC_LIB/patrol.sh"   || exit 0
. "$BIONIC_LIB/run.sh"      || exit 0
. "$BIONIC_LIB/roster.sh"   || exit 0
. "$BIONIC_LIB/binding.sh"  || exit 0
. "$BIONIC_LIB/worktree.sh" || exit 0
# patrol.sh loads time.sh only softly.
bionic_need time.sh _time_epoch

# First, above every early exit: it must reach a session with no run open.
printf '%s\n' "$SS_STANDING"

# The run verdict reads every plan, so only an engaged session asks for it.
bionic_engaged_raw && BIONIC_CONTEXT_WANT_RUN=1

# `pwd -P`: stock macOS ships no `realpath`.
HOOK_ROOT="$(cd "$_bl_dir/.." 2>/dev/null && pwd -P)" || HOOK_ROOT=""
[ -n "$HOOK_ROOT" ] || HOOK_ROOT="$_bl_dir/.."

# stderr stays open: this hook is the one reader that shows lib/session.sh's divergence warning.
bionic_context || exit 0

pfield() {  # <jq path> -> the field, or empty
  command -v jq >/dev/null 2>&1 || return 0
  bionic_jq "$1"
}
SOURCE="$(pfield .source)"

# A symlinked `.bionic` is never a root.
[ -d "$BIONIC_ROOT/.bionic" ] && [ ! -L "$BIONIC_ROOT/.bionic" ] || exit 0
TMP="$BIONIC_ROOT/.bionic/tmp"

# A read compares a run's log with its copy only from the last line it found the same; the whole comparison runs
# here, once a session, for every copy this repository's home holds.
! bionic_need log.sh log_mend_all || log_mend_all "$BIONIC_ROOT" >/dev/null 2>&1

# The load record, .bionic/tmp/loaded-<sid>.state, when the CLI launched this: root=, commit= (a
# checkout only), started=, cwd=, and `<sha256> <path>` per file the CLI snapshots at start. It
# outlives its session; a sibling and a move replace a planted link, never write through it.
ss_load_record() {
  local root top commit="" rec tmpf f cwd
  local -a files=()
  [ -n "${CLAUDE_PLUGIN_ROOT:-}" ] && [ -n "${BIONIC_SID:-}" ] || return 0
  root="$(cd "$CLAUDE_PLUGIN_ROOT" 2>/dev/null && pwd -P)" || return 0
  [ -n "$root" ] && [ -d "$TMP" ] || return 0
  # A checkout's top is the root or its parent.
  top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)" && top="$(cd "$top" 2>/dev/null && pwd -P)" || top=""
  if [ -n "$top" ] && { [ "$top" = "$root" ] || [ "$top/payload" = "$root" ]; }; then
    commit="$(git -C "$root" rev-parse HEAD 2>/dev/null)" || commit=""
  fi
  while IFS= read -r f; do [ -n "$f" ] && files+=("$f"); done <<SS_LOADED_FILES
$(cd "$root" 2>/dev/null && {
    [ -f hooks/hooks.json ] && printf '%s\n' hooks/hooks.json
    for d in skills agents; do [ -d "$d" ] && find -L "$d" -type f -name '*.md' 2>/dev/null; done
    [ -d commands ] && find -L commands -maxdepth 1 -type f -name '*.md' 2>/dev/null
  } | LC_ALL=C sort)
SS_LOADED_FILES
  # cwd= follows started=, for a reader that stops at a key it does not know.
  cwd="$(cd "${BIONIC_CWD:-$PWD}" 2>/dev/null && pwd -P)" || cwd=""
  rec="$TMP/loaded-$BIONIC_SID.state"
  bionic_need root.sh bionic_new && bionic_new "$TMP/.loaded-$BIONIC_SID" || return 0
  tmpf="$BIONIC_NEW"
  {
    printf 'root=%s\n' "$root"
    [ -n "$commit" ] && printf 'commit=%s\n' "$commit"
    printf 'started=%s\n' "$(iso_now)"
    [ -n "$cwd" ] && printf 'cwd=%s\n' "$cwd"
    if [ "${#files[@]}" -gt 0 ]; then
      ( cd "$root" && if command -v shasum >/dev/null 2>&1; then shasum -a 256 -- "${files[@]}"; else sha256sum -- "${files[@]}"; fi ) 2>/dev/null \
        | while read -r h p; do printf '%s %s\n' "$h" "$p"; done
    fi
  } >| "$tmpf" 2>/dev/null && mv -f "$tmpf" "$rec" 2>/dev/null || rm -f "$tmpf" 2>/dev/null
  return 0
}
ss_load_record

ENV_SID="${CLAUDE_CODE_SESSION_ID:-}"
# The payload's own id, not the resolved BIONIC_SID: beside the other two it tells an agreement
# from a coincidence.
PAYLOAD_SID="$(pfield .session_id)"
PID_SID=""
PIDFILE="$(claude_home)/sessions/$PPID.json"
if [ -f "$PIDFILE" ] && [ ! -L "$PIDFILE" ] && command -v jq >/dev/null 2>&1; then
  PID_SID="$(jq -r '.sessionId // empty' "$PIDFILE" 2>/dev/null)"
fi

# Not engaged: one line naming the run and the skill. Two or more runs, or engaged and unbound: the
# set and the bind verb, never one run guessed.
RUNS="$(open_runs "$BIONIC_ROOT")" || RUNS=""
N=$(printf '%s\n' "$RUNS" | grep -c '.')

# Only live runs are listed; the quiet rest are one count.
LIVE=""; QUIET=0
if [ "$N" -ge 2 ]; then
  LIVE="$(live_runs "$BIONIC_ROOT" "$RUNS")" || LIVE=""
  QUIET=$((N - $(printf '%s\n' "$LIVE" | grep -c '.')))
fi

# The display is capped, newest first; headers name the true count. Paths print relative to the
# docs root, as `bind` takes them.
RUN_LIST_CAP=8
DOCS="$(docs_root "$BIONIC_ROOT" 2>/dev/null)" || DOCS=""
print_runs() {  # <newline-separated runs> -> the capped, docs-root-relative listing
  local runs="$1" total shown=0 _p
  total=$(printf '%s\n' "$runs" | grep -c '.')
  while IFS= read -r _p; do
    [ -n "$_p" ] || continue
    shown=$((shown + 1))
    [ "$shown" -le "$RUN_LIST_CAP" ] || continue
    if [ -n "$DOCS" ]; then
      printf '  %s\n' "${_p#"$DOCS"/}"
    else
      printf '  %s\n' "$_p"
    fi
  done <<EOF
$runs
EOF
  if [ "$total" -gt "$RUN_LIST_CAP" ]; then
    printf '  … and %s more — bind names any open plan\n' "$((total - RUN_LIST_CAP))"
  fi
  return 0
}

# Printed only when some open run is quiet.
print_quiet_line() {
  [ "$QUIET" -gt 0 ] || return 0
  printf 'bionic: %s quiet open run(s) — bind names any of them\n' "$QUIET"
}

# The step and the resume door are the reader's answers over lib/proof.sh's fold, one plan a start;
# without proof.sh neither prints, and a failed fold (2) prints as unread.
SS_FACTS_PLAN=""; SS_FACTS=""; SS_ANSWER=""; SS_UNREAD="not read — the run's facts could not be read"
ss_ask() {  # <plan> <reader question fn> -> SS_ANSWER; 2 when the facts cannot be read
  SS_ANSWER=""
  if [ "$SS_FACTS_PLAN" != "$1" ]; then
    bionic_need proof.sh _proof_facts && _proof_reader_load || return 1
    SS_FACTS="$(_proof_facts "$1")" || { SS_FACTS=""; return 2; }
    SS_FACTS_PLAN="$1"
  fi
  SS_ANSWER="$( reader_facts() { printf '%s' "$SS_FACTS"; }; "$2" "$1" 2>/dev/null )"
}

# The plan comes off `session_run`'s marker, the one binding fact.
print_bound_line() {  # <verdict "bound-open <plan>">
  local verdict="$1" bplan step relplan
  bplan="${verdict#bound-open }"
  if [ -n "$DOCS" ]; then relplan="${bplan#"$DOCS"/}"; else relplan="$bplan"; fi
  ss_ask "$bplan" reader_q_step
  [ $? -ne 2 ] || { printf 'bionic: bound to %s — current: %s\n' "$relplan" "$SS_UNREAD"; return 0; }
  step="$(printf '%s\n' "$SS_ANSWER" | sed -n 's/^n=//p' | tr -dc '0-9T')"
  printf 'bionic: bound to %s — current: %s\n' "$relplan" "$step"
  # A numeric step only: any other names no step file.
  case "$step" in
    [0-9]|[0-9][0-9]) printf '  step file: %s/skills/canonical-sdlc/steps/%s.md\n' "$HOOK_ROOT" "$step" ;;
  esac
}

# After a clear, resume or compact, the handoff of the bound plan (unbound, the newest open one) is
# the resume door when `handoff_is_one` accepts its file.
SS_DOOR=""
case "${SOURCE:-}" in
  clear|resume|compact)
    if [ "${BIONIC_RUN_WORD:-}" = bound-open ] && [ -n "${BIONIC_RUN_PLAN:-}" ]; then SS_DOOR_PLAN="$BIONIC_RUN_PLAN"
    else SS_DOOR_PLAN="$(printf '%s\n' "$RUNS" | head -n 1)"; fi
    if [ -n "$SS_DOOR_PLAN" ] && [ -f "$SS_DOOR_PLAN" ]; then
      ss_ask "$SS_DOOR_PLAN" reader_q_handoff
      [ $? -ne 2 ] || SS_DOOR="bionic: the resume door is $SS_UNREAD; start again to be offered it"
      SS_DOOR_REL="$(printf '%s\n' "$SS_ANSWER" | sed -n 's/^path=//p')"
      case "$SS_DOOR_REL" in
        '') SS_DOOR_FILE="" ;;
        /*) SS_DOOR_FILE="$SS_DOOR_REL" ;;
        *)  SS_DOOR_FILE="$BIONIC_ROOT/$SS_DOOR_REL" ;;
      esac
      # The line is whole and absolute so it runs as printed from any directory.
      if [ -n "$SS_DOOR_FILE" ] && bionic_need handoff.sh handoff_is_one && handoff_is_one "$SS_DOOR_FILE" no-link \
         && bionic_need refuse.sh refuse_shell_word && [ -f "$HOOK_ROOT/hooks/session-poker.sh" ]; then
        SS_DOOR="bionic: resume with: bash $(refuse_shell_word "$HOOK_ROOT/hooks/session-poker.sh") resume $(refuse_shell_word "$SS_DOOR_FILE")"
      fi
    fi ;;
esac

if [ "$N" -eq 1 ]; then
  PLAN="$RUNS"
  if [ "$BIONIC_ENGAGED" != 1 ]; then
    if [ -n "$SS_DOOR" ]; then printf '%s\n' "$SS_DOOR"
    else printf 'bionic: an open run exists here (%s) — invoke /bionic:canonical-sdlc to engage it\n' "$PLAN"; fi
    exit 0
  else
    case "$BIONIC_RUN_WORD" in
      bound-open) print_bound_line "$BIONIC_RUN_WORD $BIONIC_RUN_PLAN"; [ -z "$SS_DOOR" ] || printf '%s\n' "$SS_DOOR" ;;
      # Engaged and unbound: the N>=2 arm's lines. A live holder (`bind_holders`) is named, so the
      # offered bind is not taken by reflex.
      *)
        SS_HELD_BY=""
        if [ -n "$BIONIC_SID" ] && bind_holders "$BIONIC_ROOT" "$BIONIC_SID" "$PLAN" 2>/dev/null; then
          SS_LIVE=$(patrol_live_session_ids 2>/dev/null) || SS_LIVE=""
          while IFS= read -r _h; do
            [ -n "$_h" ] || continue
            case "
$SS_LIVE
" in
              *"
$_h
"*) SS_HELD_BY="$_h"; break ;;
            esac
          done <<< "$BIND_HOLDERS"
        fi
        if [ -n "$SS_DOOR" ]; then
          printf '%s\n' "$SS_DOOR"
        elif [ -n "$SS_HELD_BY" ]; then
          printf 'bionic: 1 open run exists here and live session %s holds it; this session is not bound to it — bind with: bash %s/hooks/session-poker.sh bind <plan> only if this session is resuming that run\n' \
            "${SS_HELD_BY:0:8}" "$HOOK_ROOT"
        else
          printf 'bionic: 1 open run exists here and this session is not bound to it — bind with: bash %s/hooks/session-poker.sh bind <plan>\n' \
            "$HOOK_ROOT"
        fi
        print_runs "$RUNS"
        ;;
    esac
  fi
elif [ "$N" -ge 2 ]; then
  if [ "$BIONIC_ENGAGED" != 1 ]; then
    if [ -n "$SS_DOOR" ]; then printf '%s\n' "$SS_DOOR"
    else printf 'bionic: %s open runs exist here — invoke /bionic:canonical-sdlc, then bind the one you mean with: bash %s/hooks/session-poker.sh bind <plan>\n' \
      "$N" "$HOOK_ROOT"; fi
    print_runs "$LIVE"
    print_quiet_line
    exit 0
  else
    case "$BIONIC_RUN_WORD" in
      bound-open) print_bound_line "$BIONIC_RUN_WORD $BIONIC_RUN_PLAN"; [ -z "$SS_DOOR" ] || printf '%s\n' "$SS_DOOR" ;;
      *)
        if [ -n "$SS_DOOR" ]; then printf '%s\n' "$SS_DOOR"
        else printf 'bionic: %s open runs exist here and this session is not bound to one — bind with: bash %s/hooks/session-poker.sh bind <plan>\n' \
          "$N" "$HOOK_ROOT"; fi
        print_runs "$LIVE"
        print_quiet_line
        ;;
    esac
  fi
fi

AGREE="agree"
_first=""
for _v in "$ENV_SID" "$PAYLOAD_SID" "$PID_SID"; do
  [ -n "$_v" ] || continue
  if [ -z "$_first" ]; then _first="$_v"; continue; fi
  [ "$_v" = "$_first" ] || AGREE="DIVERGE"
done

# Open rows by name, closed by the one close predicate; one awk reads every roster, since an awk
# per file passes the hook timeout at a few hundred dead sessions.
ROSTER_MANIFEST=""
for RF in "$TMP"/roster-*.state; do
  [ -f "$RF" ] || continue
  [ -L "$RF" ] && continue
  OSID="${RF##*/}"; OSID="${OSID#roster-}"; OSID="${OSID%.state}"
  [ -n "$OSID" ] || continue
  if [ -n "$BIONIC_SID" ] && [ "$OSID" = "$BIONIC_SID" ]; then continue; fi
  LEDGER="$TMP/sweeper-$OSID.state"
  if [ ! -f "$LEDGER" ] || [ -L "$LEDGER" ]; then LEDGER=""; fi
  ROSTER_MANIFEST="${ROSTER_MANIFEST}${OSID}	${RF}	${LEDGER}
"
done

ROSTERS=""
if [ -n "$ROSTER_MANIFEST" ]; then
  ROSTER_RAW="$(printf '%s' "$ROSTER_MANIFEST" | roster_open_counts)"
  if [ -n "$ROSTER_RAW" ]; then
    # `$'\t'`, not `$(printf '\t')`, which would fork once per roster.
    while IFS=$'\t' read -r OSID N RF; do
      [ -n "$OSID" ] || continue
      ROSTERS="${ROSTERS}  ${OSID:0:8} — $N open row(s) — ${RF##*/}
"
    done <<EOF
$ROSTER_RAW
EOF
  fi
fi

# A copy of lib/detect.sh `_detect_bound_kill` and `_detect_bound_kill_tree`, kept in step: wanting
# that library would fail this detector closed. The group is checked, since `set -m` can be refused.
ss_bound_kill_tree() {  # <pid> — TERM <pid> and every descendant of it
  local root="$1" table frontier next generations=0 victims victim
  # One `ps -A` snapshot, walked by generation; the cap is a rail.
  table="$(ps -Ao pid=,ppid= 2>/dev/null)"
  victims="$root"; frontier="$root"
  while [ -n "$frontier" ] && [ "$generations" -lt 16 ]; do
    next="$(printf '%s\n' "$table" | awk -v parents="$frontier" \
      'BEGIN { n = split(parents, a, " "); for (i = 1; i <= n; i++) P[a[i]] = 1 }
       P[$2] { print $1 }')"
    [ -n "$next" ] || break
    victims="$victims $next"
    frontier="$next"
    generations=$((generations + 1))
  done
  # The root first, so a job still spawning cannot outrun the sweep.
  for victim in $victims; do kill -TERM "$victim" 2>/dev/null; done
  return 0
}

ss_bound_kill() {  # <pid> — stop the bounded sweep and its children, group or no group
  local pid="${1:-}" pgid
  [ -n "$pid" ] || return 0
  pgid="$(ps -o pgid= -p "$pid" 2>/dev/null)"
  pgid="${pgid//[!0-9]/}"
  # Empty: `ps` could not answer, and the group signal still goes first.
  if [ -z "$pgid" ] || [ "$pgid" = "$pid" ]; then
    kill -TERM "-${pid}" 2>/dev/null && return 0
  fi
  ss_bound_kill_tree "$pid"
  return 0
}

# As lib/detect.sh `detect_bounded`: its own process group, every descendant signalled at the bound,
# stdout to a file. The bound is whole seconds, polled every 0.1s.
SS_POLL_TICKS_PER_SEC=10
ss_bounded_sweep() {  # <poker path> <bound seconds> [sweep flag...] -> stdout; rc mirrors sweep, 124 on timeout
  local poker="$1" limit="$2" pid ticks=0 max_ticks rc out had_monitor
  shift 2
  max_ticks=$(( limit * SS_POLL_TICKS_PER_SEC ))
  out="/dev/null"
  ! bionic_need root.sh bionic_new || ! bionic_new "${TMPDIR:-/tmp}/bionic-sweep" || out="$BIONIC_NEW"
  case "$-" in *m*) had_monitor=yes ;; *) had_monitor=no ;; esac
  # Where `set -m` is refused bash prints a setpgid line on the user's screen: the braces send it to
  # /dev/null, fd 9 holds the real stderr, and the child closes fd 9, so no stream outlives the bound.
  { set -m
    ( cd "$BIONIC_ROOT" 2>/dev/null && bash "$poker" sweep "$@" ) </dev/null >"$out" 2>/dev/null 9>&- &
    pid=$!
    [ "$had_monitor" = "yes" ] || set +m
  } 9>&2 2>/dev/null
  if command -v sleep >/dev/null 2>&1; then
    while kill -0 "$pid" 2>/dev/null; do
      if [ "$ticks" -ge "$max_ticks" ]; then
        ss_bound_kill "$pid"
        wait "$pid" 2>/dev/null
        [ -s "$out" ] && cat "$out"
        rm -f "$out" 2>/dev/null
        return 124
      fi
      sleep 0.1
      ticks=$((ticks + 1))
    done
  fi
  wait "$pid"; rc=$?
  [ -s "$out" ] && cat "$out"
  rm -f "$out" 2>/dev/null
  return "$rc"
}

# Predecessor watches, by `watch_state`'s alive rule; this session's own is not listed.
WATCHES=""
for WF in "$TMP"/watch-*.state; do
  [ -f "$WF" ] && [ ! -L "$WF" ] || continue
  OSID="${WF##*/}"; OSID="${OSID#watch-}"; OSID="${OSID%.state}"
  [ -n "$OSID" ] || continue
  if [ -n "$BIONIC_SID" ] && [ "$OSID" = "$BIONIC_SID" ]; then continue; fi
  watch_mend "$BIONIC_ROOT" "$OSID" 2>/dev/null || :
  WS="$(watch_state "$BIONIC_ROOT" "$OSID" 2>/dev/null)" || continue
  case "$WS" in
    watching\ *) WS="watching (pid $(printf '%s' "${WS#watching }" | cut -d' ' -f1))" ;;
    stopped\ *)  WS="stopped without a word (pid ${WS#stopped })" ;;
    resting\ *)  WS="resting (${WS#resting })" ;;
  esac
  WATCHES="${WATCHES}  ${OSID:0:8} — watch ${WS}
"
done

# A `.bionic` link is reported only when it resolves outside the main root (`worktree_legacy_links`).
LINKS=""
while IFS= read -r LN; do
  [ -n "$LN" ] || continue
  LINKS="${LINKS}  ${LN#"$BIONIC_ROOT"/} -> $(readlink "$LN" 2>/dev/null)
"
done < <(worktree_legacy_links "$BIONIC_ROOT")

# `--window` defers a dead session younger than one Patrol interval, so what was just reported
# survives. rc 0 or 1 is silent and clears the marker; 2 or 124 leaves it and one line.
SWEEP_FAIL_LINE=""
if [ -d "$TMP" ] && [ ! -L "$TMP" ]; then
  SS_POKER="$HOOK_ROOT/hooks/session-poker.sh"
  if [ -f "$SS_POKER" ]; then
    SS_BOUND="${BIONIC_SWEEP_BOUND_SECONDS:-10}"
    ss_bounded_sweep "$SS_POKER" "$SS_BOUND" --window >/dev/null
    SS_RC=$?
    SWEEP_MARKER="$TMP/sweep-failed.state"
    case "$SS_RC" in
      0|1)
        rm -f "$SWEEP_MARKER" 2>/dev/null
        ;;
      *)
        printf 'sweep-failed/v1|at=%s|rc=%s\n' \
          "$(iso_now)" "$SS_RC" > "$SWEEP_MARKER" 2>/dev/null
        SWEEP_FAIL_LINE="bionic: the automatic dead-session sweep failed (rc=${SS_RC}) — run /bionic:doctor for the fix"
        ;;
    esac
  fi
fi

# Silent with nothing found; a sweep failure still prints its line.
if [ -z "$ROSTERS" ] && [ -z "$WATCHES" ] && [ -z "$LINKS" ] && [ "$AGREE" = "agree" ]; then
  [ -n "$SWEEP_FAIL_LINE" ] && printf '%s\n' "$SWEEP_FAIL_LINE"
  exit 0
fi

# The title line attributes the block.
printf 'bionic session-start (source: %s) — state the previous conversation left on this project.\n' \
  "${SOURCE:-unknown}"
printf 'session-id: env=%s payload=%s pidfile=%s — %s\n' \
  "${ENV_SID:-absent}" "${PAYLOAD_SID:-absent}" "${PID_SID:-absent}" "$AGREE"
if [ -n "$ROSTERS" ]; then
  printf 'predecessor rosters:\n%s' "$ROSTERS"
fi
if [ -n "$WATCHES" ]; then
  printf 'predecessor watches:\n%s' "$WATCHES"
fi
if [ -n "$LINKS" ]; then
  printf 'legacy .bionic symlinks:\n%s' "$LINKS"
fi
printf 'adopt: bash %s/hooks/session-poker.sh adopt — before the first dispatch\n' "$HOOK_ROOT"
[ -n "$SWEEP_FAIL_LINE" ] && printf '%s\n' "$SWEEP_FAIL_LINE"

exit 0
