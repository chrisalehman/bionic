#!/bin/bash
# hooks/stop-orders.sh — stop orders and the batch stand-down. Registered on no channel.
# [WALL: tests/stop-orders.test.sh]
#
#     bash <plugin-root>/hooks/stop-orders.sh order <target> [--at <epoch>] [--by human|patrol]
#     bash <plugin-root>/hooks/stop-orders.sh stopped <name>
#     bash <plugin-root>/hooks/stop-orders.sh unrostered <name> '<why>' [--at <epoch>]
#     bash <plugin-root>/hooks/stop-orders.sh standdown
#
# ORDER records that someone asked for an agent's stop and prints what stopping gives up. It is an
# instruction, not evidence: the stop guard (lib/stop.sh) reads it off disk, since a PreToolUse
# payload says nothing of who asked. An order is current for ORDER_TTL_SECONDS, so it cannot open
# the wall for a later dispatch that reuses the name.
#
# STOPPED closes a stopped agent's row through the sweeper's `ack --by human`, after the agent is
# gone: a fresh panel must not list it. MET, WAIVED, FOLLOW-UP and a reader UNMET for want of its
# message alone (`unsaid=`) close `landed`, other UNMET and a STILL-LIVE row whose agent is gone
# `abandoned`; else, an unknown name and a stale panel are refused. A landing's mark closes `landed`.
#
# UNROSTERED records the orchestrator's word that a listed agent is one no roster of the project
# holds: `stop-unrostered/v1|…|by=orchestrator|why=…|target=<name>`. The guard honours it once
# within the TTL and writes the stop onto the roster; it is never an order.
#
# STANDDOWN lists, with a stop address, every row whose contract landed (the mark, MET against a
# declared artifact, WAIVED, or acked while still listed), reports each row's tree as it stands
# under LEASES, and lists the rest as LEFT ALONE. It stops, merges and removes nothing. The landing
# predicate is `session-sweeper.sh verdict`'s; this script parses its lines.
#
# FILES, under .bionic/tmp/: roster-<session>.state and sweeper-<session>.state are read;
# stop-orders-<session>.state, append-only, is this script's.
#
# Exit codes:
#   0 — the order was recorded / the row was acked / the stand-down was computed
#   2 — usage error, or a refusal (a symlinked or unwritable state path, or a `stopped` or
#       `unrostered` name the rules above refuse)
#   3 — no session key (CLAUDE_CODE_SESSION_ID); nothing read, nothing written

set -u

# The usage names the copy that ran; CLAUDE_PLUGIN_ROOT is unset outside a plugin context.
HOOK_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$(dirname "$0")"

ORDER_SCHEMA="stop-order/v1"
UNROSTERED_SCHEMA="stop-unrostered/v1"
ROSTER_VERSION="v1"

# lib/stop.sh's SG_ORDER_TTL_S reads the same value.
ORDER_TTL_SECONDS=1800

say() { printf 'stop-orders: %s\n' "$1"; }
die() { printf 'stop-orders: %s\n' "$1" >&2; }

usage() {  # [message]
  [ $# -gt 0 ] && die "$1"
  die "Usage:"
  die "  bash ${HOOK_DIR}/stop-orders.sh order <target> [--at <epoch>] [--by human|patrol]"
  die "        record a stop order and print what stopping gives up"
  die "  bash ${HOOK_DIR}/stop-orders.sh stopped <name>"
  die "        close the row of an agent you have stopped (the sweeper's ack, reason landed or abandoned)"
  die "  bash ${HOOK_DIR}/stop-orders.sh unrostered <name> '<why>' [--at <epoch>]"
  die "        record the orchestrator's word that a listed agent is one the roster never saw"
  die "  bash ${HOOK_DIR}/stop-orders.sh standdown"
  die "        list every landed row with an address you can stop it by"
  exit 2
}

[ $# -ge 1 ] || usage "no verb given."
VERB="$1"; shift

ORDER_TARGET=""
ORDER_WHY=""
ORDER_AT=""
# Who said stop: a closed set, since the stop guard prints it back. A caller that names no author
# is a person at a terminal; the Patrol orders the stop of a MET row whose agent is still listed.
ORDER_BY="human"
case "$VERB" in
  order)
    [ $# -ge 1 ] || usage "order needs a target."
    case "$1" in -*) usage "the target comes first: '$1' is an option, not a target." ;; esac
    ORDER_TARGET="$1"; shift
    while [ $# -gt 0 ]; do
      case "$1" in
        # `--at` lets a suite place an order either side of the window; backdating only expires it sooner.
        --at)
          [ $# -ge 2 ] || usage "--at needs an epoch."
          case "$2" in ''|*[!0-9]*) usage "--at takes epoch seconds; got '$2'." ;; esac
          ORDER_AT="$2"; shift 2 ;;
        --by)
          [ $# -ge 2 ] || usage "--by needs a value."
          case "$2" in
            human|patrol) ORDER_BY="$2" ;;
            *) usage "--by takes human or patrol; got '$2'." ;;
          esac
          shift 2 ;;
        *) usage "unknown argument: $1" ;;
      esac
    done
    ;;
  stopped)
    [ $# -ge 1 ] || usage "stopped needs a target."
    case "$1" in -*) usage "the target comes first: '$1' is an option, not a target." ;; esac
    ORDER_TARGET="$1"; shift
    [ $# -eq 0 ] || usage "stopped takes one target and no options; got $1."
    ;;
  unrostered)
    [ $# -ge 2 ] || usage "unrostered needs a name and a reason: unrostered <name> '<why>'."
    case "$1" in -*) usage "the target comes first: '$1' is an option, not a target." ;; esac
    ORDER_TARGET="$1"; ORDER_WHY="$2"; shift 2
    while [ $# -gt 0 ]; do
      case "$1" in
        --at)
          [ $# -ge 2 ] || usage "--at needs an epoch."
          case "$2" in ''|*[!0-9]*) usage "--at takes epoch seconds; got '$2'." ;; esac
          ORDER_AT="$2"; shift 2 ;;
        *) usage "unknown argument: $1" ;;
      esac
    done
    ;;
  standdown)
    [ $# -eq 0 ] || usage "standdown takes no arguments; got $#."
    ;;
  *) usage "unknown verb: $VERB" ;;
esac

# Fails open: a reporting verb must not die with what it reports on.
BIONIC_LIB_WANT="root.sh session.sh agents.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_open "stop-orders"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# The live set annotates a LEFT ALONE row with whether its agent still exists.
# shellcheck source=/dev/null
. "$BIONIC_LIB/agents.sh"

# The roster's file name is built from this key, so it is spelled as the walls that wrote it.
SESSION_ID=$(session_id "" 2>/dev/null) || SESSION_ID=""
if [ -z "$SESSION_ID" ]; then
  die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
  die "Both verbs answer for ONE session's roster. Run this from inside a Claude Code"
  die "session; nothing was read and nothing was written."
  exit 3
fi

REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2

# stopped_row_back <name> -> the plan row running under <name> returned to pending, its launch taken
# back by units_row_back, and said; 1 when no open-run row runs under the name or the take-back failed.
stopped_row_back() {
  local run plan rows id
  bionic_need run.sh session_run && bionic_need units.sh units_row_back || return 1
  run="$(session_run "$REPO_REAL" "$SESSION_ID" 2>/dev/null)" || return 1
  case "$run" in 'bound-open '*) plan="${run#bound-open }" ;; *) return 1 ;; esac
  rows="$(units_rows "$plan" 2>/dev/null)" || return 1
  id="$(printf '%s\n' "$rows" | awk -F'\t' -v n="$1" '$10 == "active" && $5 == n { print $1; exit }')"
  [ -n "$id" ] || return 1
  if ! units_row_back "$plan" "$id"; then
    die "stopped: $1 — its row $id still reads running: its launch could not be taken back; stopped $1 again takes it back."
    return 1
  fi
  say "stopped: $1 — its row $id is pending again, its launch taken back, and is offered at the next tick."
}

BIONIC_DIR="$REPO_REAL/.bionic"
STATE_DIR="$BIONIC_DIR/tmp"
# A symlink anywhere on the write path is refused, never followed: a repo controls its own .bionic/.
for _component in "$BIONIC_DIR" "$STATE_DIR"; do
  if [ -L "$_component" ]; then
    die "REFUSED — $_component is a symbolic link."
    die "The state directory must be a real directory inside the repo. Remove the link"
    die "and re-run; nothing was written."
    exit 2
  fi
done

# This session's transcript, found as hooks/stop-check.sh finds it; empty leaves the annotation off.
own_transcript() {  # -> the transcript file of THIS session, or nothing
  local projects slug d
  projects="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
  if bionic_need detect.sh project_slug; then
    for slug in "$(project_slug "$PWD")" "$(project_slug "$REPO_REAL")"; do
      [ -n "$slug" ] && [ -f "$projects/$slug/$SESSION_ID.jsonl" ] || continue
      printf '%s\n' "$projects/$slug/$SESSION_ID.jsonl"; return 0
    done
  fi
  for d in "$projects"/*/"$SESSION_ID.jsonl"; do
    [ -f "$d" ] && { printf '%s\n' "$d"; return 0; }
  done
  return 1
}

bionic_need roster.sh roster_path
ROSTER_FILE="$(roster_path "$REPO_REAL" "$SESSION_ID")"
ORDERS_FILE="$STATE_DIR/stop-orders-${SESSION_ID}.state"

if [ -L "$ORDERS_FILE" ]; then
  die "REFUSED — $ORDERS_FILE is a symbolic link; nothing was written through it."
  die "Remove it and re-run."
  exit 2
fi

SWEEPER="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/session-sweeper.sh"

# The machine's clock, never a suite's pinned one.
now_epoch() { date -u +%s; }
bionic_need time.sh _time_epoch

bionic_need fields.sh line_field_v

# Values are pipe-delimited key=value, so a `|`, newline or control character is folded to a space
# by line_field_clean, cut at 400, the way hooks/session-sweeper.sh's clean() does.
#
# The roster is append-only and a contract advances along it, so the last row of a name is
# authoritative. It is folded once into two index-aligned arrays: a per-row walk was quadratic
# in processes, and a pattern lookup over one long string is quadratic in bash.
ROSTER_NAMES=(); ROSTER_ROWS=()     # index-aligned; empty until fold_roster runs

fold_roster() {
  ROSTER_NAMES=(); ROSTER_ROWS=()
  [ -L "$ROSTER_FILE" ] && return 0
  [ -f "$ROSTER_FILE" ] || return 0
  local _fn _frow
  # The name is normalised as line_field_clean does. A here-document, since a piped `while` runs
  # in a subshell; `$'\t'`, since an IFS prefix's command substitution would run every iteration.
  while IFS=$'\t' read -r _fn _frow || [ -n "$_fn" ]; do
    [ -n "$_fn" ] || continue
    ROSTER_NAMES[${#ROSTER_NAMES[@]}]="$_fn"
    ROSTER_ROWS[${#ROSTER_ROWS[@]}]="$_frow"
  done <<EOF
$(awk -v pfx="roster-state/${ROSTER_VERSION}|" '
    index($0, pfx) != 1 { next }
    {
      name = ""; got = 0
      nf = split($0, f, "|")
      for (i = 1; i <= nf; i++) {
        # FIRST name= field wins, empty or not — line_field takes the first and so did the
        # comparison this fold replaces. A forged later name= must not overrule the writer.
        if (!got && substr(f[i], 1, 5) == "name=") { name = substr(f[i], 6); got = 1 }
      }
      gsub(/[[:cntrl:]]/, " ", name)
      gsub(/  +/, " ", name)
      sub(/^ +/, "", name)
      sub(/ +$/, "", name)
      name = substr(name, 1, 400)
      # An empty name could never match a caller name, which the standdown loop already
      # requires to be non-empty, so it is dropped rather than carried.
      if (name == "") next
      if (!(name in row)) order[++n] = name
      row[name] = $0
    }
    END { for (i = 1; i <= n; i++) printf "%s\t%s\n", order[i], row[order[i]] }
  ' "$ROSTER_FILE" 2>/dev/null)
EOF
}

# The latest row for one name, by whole-value equality (`w4-s1` never answers `w4-s10`); empty
# when the roster has none.
roster_row_for() {  # <name>
  local want="$1" i=0 n=${#ROSTER_NAMES[@]}
  while [ "$i" -lt "$n" ]; do
    if [ "${ROSTER_NAMES[$i]}" = "$want" ]; then
      printf '%s\n' "${ROSTER_ROWS[$i]}"
      return 0
    fi
    i=$((i + 1))
  done
  printf '\n'
}

# The address TaskStop takes: the recorded teammate address, else the transcript id, else the name.
stop_address() {  # <roster-row> <name>
  local row="$1" name="$2" tm aid
  tm=$(line_field "$row" teammate_id)
  [ -n "$tm" ] && { printf '%s\n' "$tm"; return 0; }
  aid=$(line_field "$row" agent_id)
  [ -n "$aid" ] && { printf '%s\n' "$aid"; return 0; }
  printf '%s\n' "$name"
}

# One panel read for every verb: _live_ok is 1 only for a fresh answer, and a caller that must see
# refuses on 0. A name is matched by field equality, never as a pattern.
_live=""; _live_ok=0
read_panel() {  # -> sets _live (the fresh answer, one agent per line) and _live_ok (1 iff fresh)
  local own_tr
  _live=""; _live_ok=0
  own_tr=$(own_transcript) || own_tr=""
  [ -n "$own_tr" ] || return 0
  if _live=$(live_agents "$own_tr" 2>/dev/null); then _live_ok=1; else _live=""; fi
  return 0
}
_is_live() {  # <name> -> 0 iff the fresh answer names it; never 0 on a stale read
  [ "$_live_ok" -eq 1 ] || return 1
  printf '%s\n' "$_live" \
    | awk -F'|' -v want="$1" '$1 == want { found = 1 } END { exit found ? 0 : 1 }'
}

# order_spellings <target> -> every spelling of the agent off the project's other rosters: the name,
# the id and `name@session-<launcher's first eight>` of each confirmed or identified row whose name
# or id is the target; a typed `@session-` suffix adds the bare name. Symlinked rosters are skipped.
order_spellings() {  # <target> -> spellings, one per line
  local key="${1%@*}" f
  for f in "$STATE_DIR"/roster-*.state; do
    [ -f "$f" ] && [ ! -L "$f" ] && [ "$f" != "$ROSTER_FILE" ] || continue
    printf '%s\n' "$f"
  done | SO_KEY="$key" SO_TYPED="$1" awk "$_LINE_FIELDS_AWK"'
    function out(v) { if (v != "" && !(v in seen)) { seen[v] = 1; print v } }
    BEGIN { if (ENVIRON["SO_TYPED"] != ENVIRON["SO_KEY"]) out(ENVIRON["SO_KEY"]) }
    {
      f = $0
      while ((getline line < f) > 0) {
        if (index(line, "roster-state/") != 1) continue
        st = line_kv_of(line, "status"); if (st != "confirmed" && st != "identified") continue
        nm = line_kv_of(line, "name"); id = line_kv_of(line, "agent_id")
        if (nm == "" || (nm != ENVIRON["SO_KEY"] && id != ENVIRON["SO_KEY"])) continue
        sid = line_kv_of(line, "adopted_from"); if (sid == "") sid = line_kv_of(line, "session")
        out(nm); out(id); if (sid != "") out(nm "@session-" substr(sid, 1, 8))
      }
      close(f)
    }'
}

case "$VERB" in

  order)
    _target="$(line_field_clean "$ORDER_TARGET" 400)"
    [ -n "$_target" ] || usage "order needs a non-empty target."

    mkdir -p "$STATE_DIR" 2>/dev/null
    if [ ! -d "$STATE_DIR" ]; then
      die "REFUSED — the state directory could not be created ($STATE_DIR)."
      exit 2
    fi

    _at="${ORDER_AT:-$(now_epoch)}"
    [ -f "$ORDERS_FILE" ] || printf '# bionic stop orders — schema %s — machine-local, safe to delete\n' \
      "$ORDER_SCHEMA" >> "$ORDERS_FILE" 2>/dev/null
    # `by=` sits before `target=`: target= stays last, so the readers' anchored matches stay exact.
    if ! printf '%s|at=%s|epoch=%s|session=%s|by=%s|target=%s\n' \
         "$ORDER_SCHEMA" "$(iso_now)" "$_at" "$SESSION_ID" "$ORDER_BY" "$_target" >> "$ORDERS_FILE" 2>/dev/null; then
      die "REFUSED — the order could not be written to $ORDERS_FILE."
      die "An unrecorded order is one the stop gate will never see, so the failure is"
      die "reported rather than assumed away."
      exit 2
    fi

    # The gate translates spellings through this session's roster, so a predecessor's agent is
    # ordered under each spelling the other rosters hold, same clock and author.
    _alts=""
    if ! { [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ] \
           && SO_K="${_target%@*}" awk -F'|' 'index($0, "roster-state/") == 1 {
                for (i = 2; i <= NF; i++) if ($i == "name=" ENVIRON["SO_K"] || $i == "agent_id=" ENVIRON["SO_K"]) f = 1 }
              END { exit !f }' "$ROSTER_FILE" 2>/dev/null; }; then
      _alts="$(order_spellings "$_target")"
    fi
    while IFS= read -r _alt; do
      [ -n "$_alt" ] && [ "$_alt" != "$_target" ] || continue
      printf '%s|at=%s|epoch=%s|session=%s|by=%s|target=%s\n' \
        "$ORDER_SCHEMA" "$(iso_now)" "$_at" "$SESSION_ID" "$ORDER_BY" "$_alt" >> "$ORDERS_FILE" 2>/dev/null \
        || die "WARN — the spelling $_alt could not be recorded; a stop by it is refused."
    done <<EOF
$_alts
EOF

    say "stop ordered: $_target — the gate will pass it for the next $((ORDER_TTL_SECONDS / 60)) minutes."
    _alts_shown="$(printf '%s\n' "$_alts" | awk -v t="$_target" 'NF && $0 != t { printf "%s%s", (n++ ? ", " : ""), $0 }')"
    [ -z "$_alts_shown" ] || say "this session's roster does not hold it, so its other spellings are ordered too: $_alts_shown"
    # What is given up, from the stop library's verdict line for the name.
    if bionic_need stop.sh stop_verdict_line && [ -f "$SWEEPER" ]; then
      _line=$(stop_verdict_line "$REPO_REAL" "$SESSION_ID" "$SWEEPER" "$_target")
      if [ -n "$_line" ]; then
        _state=$(line_field "$_line" state)
        _detail=$(line_field "$_line" detail)
        case "$_state" in
          MET|WAIVED) say "its contract has landed ($_state) — nothing is given up." ;;
          *)          say "UNLANDED ($_state) — stopping gives up: $_detail" ;;
        esac
      else
        say "no contract row of that name on this session's roster — nothing is known to be given up."
      fi
    fi
    exit 0
    ;;

  stopped)
    # The ack is the close, written --by human; the sweeper records an unknown name, so the refusal
    # is decided here first. The ack frees the name for a fresh dispatch, so the agent must be gone.
    _target="$(line_field_clean "$ORDER_TARGET" 400)"
    [ -n "$_target" ] || usage "stopped needs a non-empty target."
    _us="$(/usr/bin/grep -F "|agent_id=$_target|" "$ROSTER_FILE" 2>/dev/null)"
    case $'\n'"$_us" in *$'\n''start-unchecked/v1|event=start|'*)
      if [ ! -L "$ROSTER_FILE" ] && printf '%s|event=end|at=%s|session=%s|agent_id=%s\n' start-unchecked/v1 "$(iso_now)" "$SESSION_ID" "$_target" >> "$ROSTER_FILE" 2>/dev/null; then
        say "stopped: $_target — its start without its checks is ended."
        exit 0
      fi ;;
    esac
    if [ ! -f "$SWEEPER" ]; then
      die "REFUSED — the sweeper is not beside this script ($SWEEPER); nothing was acked."
      exit 2
    fi
    _v=$( cd "$REPO_REAL" 2>/dev/null || exit 9
          CLAUDE_CODE_SESSION_ID="$SESSION_ID" bash "$SWEEPER" verdict 2>/dev/null )
    _line=$(printf '%s\n' "$_v" | grep -F 'landing-verdict/v1|' \
      | awk -v want="$_target" '{ n = split($0, f, "|"); for (i = 1; i <= n; i++)
          if (f[i] == "name=" want) { print; exit } }')
    if [ -z "$_line" ]; then
      die "REFUSED — no contract row named $_target on this session's roster; nothing was acked."
      exit 2
    fi
    # A row the Patrol acked keeps its tree until its mark licenses the removal below.
    _mark=""
    bionic_need roster.sh roster_landed && _mark="$(roster_landed "$ROSTER_FILE" "$_target" 2>/dev/null)" || _mark=""
    # The landing marks the roster of the session that ran `ready`, a predecessor's for an adopted
    # row, so the other rosters holding the name are asked too; such a mark counts only when its
    # commit is on HEAD, and the newest wins.
    _mark_sid=""
    if [ -z "$_mark" ] && declare -F roster_sessions_with_name >/dev/null 2>&1; then
      _best_at=""
      while IFS='|' read -r _msid _mstat; do
        [ -n "$_msid" ] && [ "$_msid" != "$SESSION_ID" ] || continue
        _m="$(roster_landed "$(roster_path "$REPO_REAL" "$_msid")" "$_target" 2>/dev/null)" || continue
        [ -n "$_m" ] || continue
        git -C "$REPO_REAL" merge-base --is-ancestor "${_m%%$'\t'*}" HEAD 2>/dev/null || continue
        _m_at="${_m#*$'\t'}"
        if [ -z "$_mark" ] || [ "$_m_at" \> "$_best_at" ]; then _mark="$_m"; _best_at="$_m_at"; _mark_sid="$_msid"; fi
      done <<< "$(roster_sessions_with_name "$STATE_DIR" "$_target")"
    fi
    # A name acked with its row still running has its launch taken back, behind the same panel check.
    _acked=0; _back_only=0
    if [ "$(line_field "$_line" acked)" = "yes" ]; then
      [ -n "$_mark" ] || _back_only=1
      _acked=1
    fi
    # The reason follows the verdict. STILL-LIVE is deferred to the panel: a fresh panel that does
    # not list the name outweighs a progress file. FOLLOW-UP's reply cannot come once its agent is gone.
    _state=$(line_field "$_line" state)
    _detail=$(line_field "$_line" detail)
    _still_live=0
    case "$_state" in
      MET|WAIVED|FOLLOW-UP) _reason=landed ;;
      UNMET)        _reason=abandoned
                    case "$_detail" in unsaid=*) fold_roster; role_is_readonly "$(line_field "$(roster_row_for "$_target")" subagent_type)" && _reason=landed ;; esac ;;
      STILL-LIVE)   _reason=abandoned; _still_live=1 ;;
      *)
        if [ "$_acked" -eq 1 ]; then _reason=landed; else
          die "REFUSED — $_target's contract is $_state, not landed; nothing was acked."
          exit 2
        fi
        ;;
    esac
    [ "$_acked" -eq 0 ] || _still_live=0
    # The landing's mark closes `landed` whatever the deliverable says, and the landing finished the
    # work, so no panel is read for it.
    [ -z "$_mark" ] || { _reason=landed; _still_live=0; }
    _live_ok=1; _live=""
    [ -n "$_mark" ] || read_panel
    if [ "$_live_ok" -ne 1 ]; then
      if [ "$_still_live" -eq 1 ]; then
        die "REFUSED — $_target's contract is STILL-LIVE; retry after the cadence elapses, or when a fresh panel no longer lists it."
      else
        die "REFUSED — no fresh panel reading; a verb that cannot see does not ack $_target ($_state)."
      fi
      exit 2
    fi
    if _is_live "$_target"; then
      if [ "$_still_live" -eq 1 ]; then
        die "REFUSED — $_target's contract is STILL-LIVE; retry after the cadence elapses, or when a fresh panel no longer lists it."
      else
        die "REFUSED — $_target ($_state) is still on the panel (live); stop it, then stopped closes its row."
      fi
      exit 2
    fi
    # A claimed process still matching is a fact the panel cannot speak to, so it stays refused.
    if [ "$_still_live" -eq 1 ] && grep -q 'claimed process pattern' <<< "$_detail"; then
      die "REFUSED — $_target's contract is STILL-LIVE (a claimed process pattern still matches a live process); the panel showing it gone does not close this on its own."
      exit 2
    fi
    if [ "$_still_live" -eq 1 ]; then
      _age=$(printf '%s' "$_detail" | grep -oE 'last changed [0-9]+s ago' | grep -oE '[0-9]+')
      _cad=$(printf '%s' "$_detail" | grep -oE '\([0-9]+s\)' | tr -d '()s')
      say "panel-gone overrides STILL-LIVE (progress ${_age:-?}s old, cadence ${_cad:-?}s)"
    fi
    if [ "$_back_only" -eq 1 ]; then
      if ! stopped_row_back "$_target"; then
        die "REFUSED — $_target is already acked; a second ack would say nothing new."
        exit 2
      fi
      exit 0
    elif [ "$_acked" -eq 1 ]; then
      say "stopped: $_target — its row was already closed (acked)."
    else
      if ! _ack=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                   CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                   bash "$SWEEPER" ack "$_target" --by human --reason "$_reason" 2>&1 ); then
        die "REFUSED — the sweeper could not ack $_target: $(printf '%s' "$_ack" | head -1)"
        exit 2
      fi
      [ -n "$_ack" ] && printf '%s\n' "$_ack"
      say "stopped: $_target — its row is closed (acked by human, reason $_reason)."
      [ "$_reason" != abandoned ] || stopped_row_back "$_target" || :
    fi
    # A marked row's tree goes now: the recorded tree, else the plan's cell, else the convention's,
    # removed by worktree_remove_landed, never the branch, never a tree whose head is not landed.
    if [ -n "$_mark" ]; then
      _wt_lib="${HOOK_DIR}/../payload/scripts/lib/worktree.sh"
      [ -f "$_wt_lib" ] || _wt_lib="${HOOK_DIR}/../scripts/lib/worktree.sh"
      # shellcheck source=/dev/null
      [ -f "$_wt_lib" ] && . "$_wt_lib"
      if declare -f worktree_remove_landed >/dev/null 2>&1; then
        # A tree a predecessor made is in neither record, so the plan's cell answers next.
        _tree="$(workspace_for_name "$REPO_REAL" "$SESSION_ID" "$_target" 2>/dev/null)" \
          || { [ -n "$_mark_sid" ] && _tree="$(workspace_for_name "$REPO_REAL" "$_mark_sid" "$_target" 2>/dev/null)"; } \
          || _tree="$(worktree_for_agent "$REPO_REAL" "$_target" "$SESSION_ID" "$_mark_sid" 2>/dev/null)" \
          || _tree="$(worktree_for_row "$REPO_REAL" "$_target")"
        _tbr="$(git -C "$_tree" rev-parse --abbrev-ref HEAD 2>/dev/null)"
        _c="${_mark%%$'\t'*}"
        _kept="$(worktree_remove_landed "$REPO_REAL" "$_tree" "$_c")"
        case $? in
          0) say "stopped: $_target — its tree is removed: $_tree (branch ${_tbr:-unknown} stays; landed ${_c:0:12}${_mark_sid:+; mark on roster ${_mark_sid:0:8}})" ;;
          1) say "stopped: $_target — its tree is not found: $_tree is no directory, so nothing was removed" ;;
          2) say "stopped: $_target — its tree stands: $_tree; $_kept" ;;
        esac
      fi
    fi
    exit 0
    ;;

  unrostered)
    # The orchestrator's word for what `order` cannot serve: no roster of the project holds the
    # name and a fresh panel lists it. The reason must be one plain line: folding a `|` or a line
    # break would record a sentence its author did not write.
    case "$ORDER_WHY" in
      *'|'*|*$'\n'*|*$'\r'*)
        die "REFUSED — the reason holds a | or a line break; say it in one plain line."
        exit 2
        ;;
    esac
    _target="$(line_field_clean "$ORDER_TARGET" 400)"
    _why="$(line_field_clean "$ORDER_WHY" 400)"
    [ -n "$_target" ] || usage "unrostered needs a non-empty target."
    [ -n "$_why" ] || usage "unrostered needs a reason: say why the roster never saw $_target."
    fold_roster
    if [ -n "$(roster_row_for "$_target")" ]; then
      die "REFUSED — this session's roster carries a row of $_target; stop it as any rostered agent."
      exit 2
    fi
    # A predecessor's roster still holding the name is what a `/clear` leaves until `adopt`.
    bionic_need roster.sh roster_sessions_with_name
    _held="$(roster_sessions_with_name "$STATE_DIR" "$_target")"
    if [ -n "$_held" ]; then
      while IFS='|' read -r _hsid _hstat; do
        [ -n "$_hsid" ] || continue
        die "REFUSED — $_target is on roster ${_hsid:0:8}'s row ${_hstat:-with no status}."
      done <<< "$_held"
      die "adopt it, or stop it by its own session's rules; nothing was recorded."
      exit 2
    fi
    read_panel
    if [ "$_live_ok" -ne 1 ]; then
      die "REFUSED — no fresh panel reading; a verb that cannot see does not record a stop for $_target."
      exit 2
    fi
    if ! _is_live "$_target"; then
      die "REFUSED — $_target is not listed by the fresh panel; nothing was recorded."
      exit 2
    fi
    mkdir -p "$STATE_DIR" 2>/dev/null
    if [ ! -d "$STATE_DIR" ]; then
      die "REFUSED — the state directory could not be created ($STATE_DIR)."
      exit 2
    fi
    _at="${ORDER_AT:-$(now_epoch)}"
    [ -f "$ORDERS_FILE" ] || printf '# bionic stop orders — schema %s — machine-local, safe to delete\n' \
      "$ORDER_SCHEMA" >> "$ORDERS_FILE" 2>/dev/null
    if ! printf '%s|at=%s|epoch=%s|session=%s|by=orchestrator|why=%s|target=%s\n' \
         "$UNROSTERED_SCHEMA" "$(iso_now)" "$_at" "$SESSION_ID" "$_why" "$_target" >> "$ORDERS_FILE" 2>/dev/null; then
      die "REFUSED — the record could not be written to $ORDERS_FILE."
      exit 2
    fi
    say "unrostered stop recorded: $_target — reason: $_why"
    say "the gate passes the next stop of it, once, for $((ORDER_TTL_SECONDS / 60)) minutes, and writes the stop onto the roster."
    exit 0
    ;;

  standdown)
    if [ ! -f "$SWEEPER" ]; then
      die "REFUSED — the sweeper is not beside this script ($SWEEPER)."
      die "The landing question belongs to its verdict verb; this script owns no predicate"
      die "of its own and will not guess one."
      exit 2
    fi

    _v=$( cd "$REPO_REAL" 2>/dev/null || exit 9
          CLAUDE_CODE_SESSION_ID="$SESSION_ID" bash "$SWEEPER" verdict 2>/dev/null )
    _lines=$(printf '%s\n' "$_v" | grep -F 'landing-verdict/v1|')
    if [ -z "$_lines" ]; then
      say "no contract rows on this session's roster; nothing to stand down."
      exit 0
    fi

    fold_roster

    # Standdown lands nothing: a row lands by `ready`, which marks its roster line, and its tree
    # goes at `stopped`. The worktree library maps a name to its tree; the roster library reads the mark.
    _wt_lib="${HOOK_DIR}/../payload/scripts/lib/worktree.sh"
    [ -f "$_wt_lib" ] || _wt_lib="${HOOK_DIR}/../scripts/lib/worktree.sh"
    # shellcheck source=/dev/null
    [ -f "$_wt_lib" ] && . "$_wt_lib"
    bionic_need roster.sh roster_landed
    _mark_of() { declare -F roster_landed >/dev/null 2>&1 && roster_landed "$ROSTER_FILE" "$1" 2>/dev/null; }   # <name>

    # One panel read for the batch; a stale one annotates nothing.
    read_panel

    # Reports a row's tree into _landed: a marked tree stands until its stop, a MET or WAIVED one
    # with no mark has not landed, any other is left to salvage by hand.
    _land_row_tree() {  # <name> <verdict state>
      declare -f worktree_for_row >/dev/null 2>&1 || return 0
      _tree="$(worktree_for_row "$REPO_REAL" "$1")"
      [ -d "$_tree" ] || return 0
      _tbr="$(git -C "$_tree" rev-parse --abbrev-ref HEAD 2>/dev/null)"
      _tmark="$(_mark_of "$1")"
      if [ -n "$_tmark" ]; then
        _landed="${_landed}  landed $(printf '%.12s' "$_tmark") — tree stands until stopped $1: $_tree   ($1)
"
        return 0
      fi
      case "$2" in
        MET|WAIVED)
          _landed="${_landed}  not landed — tree stands: $_tree (branch ${_tbr:-unknown}); its writer says ready from it, or a person lands it with land <tree> --by-hand --reason '<why>'   ($1)
"
          ;;
        *)
          _tword="abandoned"; [ "$2" = "UNMET" ] || _tword="unlanded ($2)"
          _landed="${_landed}  ${_tword} — tree stands: $_tree (branch ${_tbr:-unknown}); remove or salvage by hand   ($1)
"
          ;;
      esac
    }

    _ready=""; _held=""; _nready=0; _nheld=0; _nlanded=0; _landed=""
    while IFS= read -r _l; do
      [ -n "$_l" ] || continue
      _name=$(line_field "$_l" name)
      _state=$(line_field "$_l" state)
      _detail=$(line_field "$_l" detail)
      [ -n "$_name" ] || continue
      _row=$(roster_row_for "$_name")
      _deliv=$(line_field "$_row" deliverable)
      _why=""; _sword="$_state"
      # Stoppable: an ack, the mark, WAIVED, or a read-only role MET with an artifact; a writer lands only by its mark.
      # Acked and gone is closed: not listed, its tree still reported. FOLLOW-UP holds the row.
      if [ "$_state" = "FOLLOW-UP" ]; then
        :
      elif [ "$(line_field "$_l" acked)" = "yes" ]; then
        if [ "$_live_ok" -eq 1 ] && ! _is_live "$_name"; then
          _land_row_tree "$_name" "$_state"
          continue
        fi
        _why="acked"
      elif _rmark="$(_mark_of "$_name")" && [ -n "$_rmark" ]; then
        _why="landed $(printf '%.12s' "$_rmark")"
      elif [ "$_state" = "WAIVED" ]; then
        _why="waived"
      elif [ "$_state" = "MET" ] && [ -n "$_deliv" ]; then
        if role_is_readonly "$(line_field "$_row" subagent_type)"; then _why="met"; else _sword="met, not landed"; fi
      fi
      if [ -n "$_why" ]; then
        _nready=$((_nready + 1))
        case "$_why" in landed*) _nlanded=$((_nlanded + 1)) ;; esac
        _ready="${_ready}  $(stop_address "$_row" "$_name")   ($_why — $_name)
"
        _land_row_tree "$_name" "$_state"
      else
        _nheld=$((_nheld + 1))
        # Whether anyone still works on a held row: `not live` is finished-but-unstopped.
        _liveness=""
        if [ "$_live_ok" -eq 1 ]; then
          if _is_live "$_name"; then _liveness="   [live]"; else _liveness="   [not live]"; fi
        fi
        _held="${_held}  $_name   ($_sword — $_detail)${_liveness}
"
      fi
    done <<EOF
$_lines
EOF

    if [ "$_nready" -gt 0 ]; then
      say "STAND DOWN — $_nready row(s) are done ($_nlanded landed); stop each by the address on its left:"
      printf '%s' "$_ready"
    elif [ -n "$_landed" ]; then
      say "no row awaits a stop; the rows below are closed and their agents gone."
    else
      say "nothing has landed; there is nobody to stand down."
    fi
    if [ -n "$_landed" ]; then
      say "LEASES — the worktree of each row this pass found, as it stands (standdown lands nothing):"
      printf '%s' "$_landed"
    fi
    if [ "$_nheld" -gt 0 ]; then
      # Named, never targeted: a batch stand-down must not end work it leaves running.
      say "LEFT ALONE — $_nheld row(s) are not stood down by this operation:"
      printf '%s' "$_held"
    fi
    say "This script stopped nothing: stopping is the harness's, and each of these passes"
    say "the stop gate on its landed contract with no observation."
    exit 0
    ;;
esac
