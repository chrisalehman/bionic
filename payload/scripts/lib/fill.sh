#!/bin/bash
# payload/scripts/lib/fill.sh — the one answer to "which rows may be dispatched now", which the tick prints and the
# stop wall refuses by; readiness is a property of the row, never of the scale.
# The width and the occupancy are the caller's, since the tick and the stop wall count them differently.
# lib/units.sh is the one table parser. Silent when sourced; bash 3.2.
#
# [WALL: tests/session-poker.test.sh]
# [WALL: tests/patrol-duties-gate.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# Soft: a copy read away from its directory still loads.
bionic_need time.sh _time_epoch || :

bionic_need units.sh units_ready
# Soft: without gate.sh the width is the open count alone.
bionic_need gate.sh gate_room || :

# Soft: without owed.sh no merge is held.
bionic_need owed.sh owed_list_plan || :

bionic_need fields.sh line_field_v

# _fill_current_field <plan> -> the run's step as lib/proof.sh `proof_step_held` answers it, sub-step letter kept,
# or "" when the run has none or its place cannot be read. Memoised per process, keyed by the plan path, with
# the Step-3 approval in _FILL_APPROVED. A process that moves a run it read through this file calls
# fill_current_forget after the write; a path that is no file is never memoised.
fill_current_forget() {  # -> drops the memo; the next reader parses whatever path it names
  _FILL_CURRENT_PLAN=""
  _FILL_CURRENT_VALUE=""
  _FILL_APPROVED=0
  _FILL_ORDER_PLAN=""
  _FILL_ORDER=""
  _FILL_REVIEW_AT=""
  _FILL_WHOLE=""
  _FILL_BUILD=""
  _FILL_HOLD_PLAN=""
  _FILL_HOLD=1
  _FILL_UNREAD=""
  _FILL_PLACES_PLAN=""
  _FILL_HOLDS_PLAN=""
  _FILL_ROOMS_PLAN=""
  _FILL_ROOMS=""
}
fill_current_forget

# fill_facts_load <plan> [build] -> the same memo and the order's, from the run's facts (lib/proof.sh's kept fold);
# rc 1, the memo untouched, when the reader cannot load.
fill_facts_load() {
  local plan="${1:-}" got l
  if [ -z "$plan" ] || [ ! -f "$plan" ]; then fill_current_forget; return 0; fi
  bionic_need proof.sh _proof_ask || return 1
  got="$(_proof_ask "$plan" _fill_facts "$plan" "${2:-}")" || return 1
  _FILL_CURRENT_VALUE=""; _FILL_APPROVED=""; _FILL_ORDER=""; _FILL_REVIEW_AT=""; _FILL_WHOLE=""; _FILL_BUILD=""
  while IFS= read -r l; do
    case "$l" in n=*) _FILL_CURRENT_VALUE="${l#n=}" ;; approved=*) _FILL_APPROVED="${l#approved=}" ;;
      given=*) _FILL_ORDER="${l#given=}" ;; review_at=*) _FILL_REVIEW_AT="${l#review_at=}" ;; whole=*) _FILL_WHOLE="${l#whole=}" ;; build=*) _FILL_BUILD="${l#build=}" ;; esac
  done <<< "$got"
  _FILL_CURRENT_PLAN="$plan"; _FILL_ORDER_PLAN="$plan"
}
_fill_facts() {  # <plan> -> n=, approved=1|0, given=<as gate_order_plan prints it>, review_at=, whole=<versions with a result>
  local f
  reader_q_step "$1" | grep '^n='
  if reader_q_approved "$1" step3 >/dev/null; then echo approved=1; else echo approved=0; fi
  reader_q_order "$1" | awk -F= '{ v[$1] = substr($0, length($1) + 2) } END { if (v["order"] == "given") printf "given=given %s \"%s\"\n", v["at"], v["said"] }'
  f="$(reader_facts "$1" -)" || return
  printf '%s\n' "$f" | awk -F'|' "$_READER_AWK$_READER_WHOLE_AWK"'
    whole_result() { w = w " " line_kv("head") }
    ev() == "proof" && line_kv("kind") == "review" && line_kv("at") > m { m = line_kv("at") } END { print "review_at=" m; print "whole=" w }'
  [ "${2:-}" != build ] || { printf build=; fill_build "$1"; }
}
# fill_build <plan> -> open|active|quiet, the build as `gate_build_open` reads it
fill_build() {
  if ! bionic_need gate.sh gate_build_open || gate_build_open "$1"; then echo open; elif gate_build_open "$1" active; then echo active; else echo quiet; fi
}
# _fill_held <plan> -> 0 while a whole run holds every start but the orchestrator's own.
_fill_held() { bionic_need follow.sh follow_hold && follow_hold "$1"; }

fill_places() {
  [ -n "$1" ] && [ "$1" = "$_FILL_PLACES_PLAN" ] || { bionic_need follow.sh follow_places && _fill_rows "$1" && { follow_places "$1" || :; } && _FILL_PLACES_PLAN="$1"; }
  [ -n "${FOLLOW_FREE:-}" ]
}

# fill_review_at <plan> -> the newest review proof's instant, or nothing; rc 1 when <plan>'s facts are not loaded.
fill_review_at() {
  [ -n "${1:-}" ] && [ "$1" = "$_FILL_CURRENT_PLAN" ] && [ "$1" = "$_FILL_ORDER_PLAN" ] || return 1
  printf '%s' "$_FILL_REVIEW_AT"
}
_fill_current_load() {  # <plan path> -> sets _FILL_CURRENT_VALUE and _FILL_APPROVED; reads at most once; 1 when the run's place cannot be read
  local plan="${1:-}" got
  if [ -n "$plan" ] && [ "$plan" = "$_FILL_CURRENT_PLAN" ]; then
    return 0
  fi
  _FILL_CURRENT_VALUE=""; _FILL_APPROVED=0; _FILL_CURRENT_PLAN=""; _FILL_UNREAD=""
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  # A place that cannot be read is no step and no approval, named by fill_place_unread.
  if ! bionic_need proof.sh proof_step_held || ! got="$(proof_step_held "$plan")"; then _FILL_UNREAD="$plan"; return 1; fi
  _FILL_CURRENT_VALUE="$(printf '%s\n' "$got" | sed -n 's/^n=//p')"
  case "$got" in *approved=1*) _FILL_APPROVED=1 ;; esac
  _FILL_CURRENT_PLAN="$plan"
}
# fill_place_unread <plan> -> 0 when the last read of <plan>'s place in this shell failed
fill_place_unread() { [ -n "${1:-}" ] && [ "$1" = "${_FILL_UNREAD:-}" ]; }
_fill_current_field() {  # <plan path> -> the raw current: value, or ""
  _fill_current_load "${1:-}"
  printf '%s' "$_FILL_CURRENT_VALUE"
}

# fill_ledger_live <plan> -> 0 live · 1 not: approved, and a numeric step of 4 or later, so an approved plan still
# in planning dispatches nothing.
fill_ledger_live() {
  local step
  fill_plan_approved "${1:-}" || return 1
  step="$(fill_step_token "${1:-}")"
  [ -n "$step" ] && [ "$step" -ge 4 ]
}

# fill_order_open <plan> -> 0, printing `given <ISO-UTC> "<words>"`, while the user's order stands; 1 when none.
# From the loaded facts, else lib/gate.sh `gate_order_plan`; without gate.sh nothing is held.
fill_order_open() {
  if [ -n "${1:-}" ] && [ "$1" = "$_FILL_ORDER_PLAN" ]; then
    [ -n "$_FILL_ORDER" ] && printf '%s\n' "$_FILL_ORDER"; return
  fi
  declare -F gate_order_plan >/dev/null 2>&1 || return 1
  gate_order_plan "${1:-}"
}

fill_plan_approved() {
  _fill_current_load "${1:-}"
  [ "$_FILL_APPROVED" = 1 ]
}

# fill_step_token <plan> -> the step with `a`/`b` taken off, or "" for anything not a step number.
fill_step_token() {
  local step
  _fill_current_load "${1:-}"
  step="${_FILL_CURRENT_VALUE%[ab]}"
  case "$step" in
    ''|*[!0-9]*) printf '' ;;
    *) printf '%s' "$step" ;;
  esac
}

# fill_ready_set <plan> <rung> <open> -> the ids dispatchable now, one per line: read-only rows whatever the gap,
# writers trimmed to it in chain order, here, so the tick and the wall agree.
fill_ready_set() {
  local plan="${1:-}" rung="${2:-}" open="${3:-}" gap rows
  fill_ledger_live "$plan" || return 0
  fill_order_open "$plan" >/dev/null && return 0
  case "$rung" in ''|*[!0-9]*) return 0 ;; esac
  case "$open" in ''|*[!0-9]*) open=0 ;; esac
  gap=$(( rung - open ))
  [ "$gap" -gt 0 ] || gap=0
  [ "$gap" -eq 0 ] || ! fill_places "$plan" || [ "$FOLLOW_FREE" -ge "$gap" ] || gap="$FOLLOW_FREE"
  rows="$(units_memoised "$plan" _fill_ready_rows "$plan" "$gap")"
  [ -z "$rows" ] || _fill_held "$plan" || printf '%s\n' "$rows"
}

# _fill_ready_rows <plan> <gap> [tagged]: under units_memoised, so the ready rows and the kinds are one parse.
_fill_ready_rows() {
  local plan="${1:-}" gap="${2:-0}" tag="${3:-}" step ready id n=0 rooms held merge own tab=$'\t'
  step="$(fill_step_token "$plan")"
  [ -n "$step" ] || return 0
  ready="$(units_ready "$plan" "$step")" || return 0
  [ -n "$ready" ] || return 0
  ready="$(fill_chain_order "$plan" "$ready")"
  held=" "
  while IFS=$'\t' read -r id _; do held="$held$id "; done < <(fill_held_ids "$plan" "$ready")
  rooms="$(fill_rooms "$plan")"
  fill_started "$plan"
  while IFS=$'\t' read -r _ _ id _; do rooms="$rooms $id=r "; done <<< "$FILL_STARTED"
  merge="$(fill_integrate_ids "$plan")"
  if [ -n "$merge" ] && fill_merge_hold "$plan" >/dev/null; then
    held="$held$merge "
  fi
  own=" $(units_orchestrator_ids "$plan" integrate)"
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    case "$held" in *" $id "*) continue ;; esac
    case "$own" in *" $id "*) [ -z "$tag" ] || printf '%s%so\n' "$id" "$tab"; continue ;; esac
    case "$rooms" in *" $id=r "*) printf '%s%s\n' "$id" "${tag:+${tab}r}"; continue ;; esac
    [ "$n" -lt "$gap" ] || continue
    printf '%s%s\n' "$id" "${tag:+${tab}w}"
    n=$((n + 1))
  done <<FILL_READY_ROWS
$ready
FILL_READY_ROWS
  return 0
}

# fill_chain_order <plan> <ids> -> the ids, longest remaining chain first: a row's size plus the heaviest path of
# open rows waiting on it (units_edges), ties by the number of one prefix, else as given; one id,
# or a table that does not parse, as given.
fill_chain_order() {
  local plan="${1:-}" ids="${2:-}" rows
  case "$ids" in *$'\n'*) ;; *) printf '%s\n' "$ids"; return 0 ;; esac
  rows="$(units_rows "$plan" 2>/dev/null)" && [ -n "$rows" ] || { printf '%s\n' "$ids"; return 0; }
  printf '\034rows\n%s\n\034edges\n%s\n\034ids\n%s\n' "$rows" "$(units_edges "$plan" 2>/dev/null)" "$ids" | awk -F'\t' '
    function chain(i,   k, c, best) {   # the heaviest path from i; a cycle adds nothing past itself
      if (i in f) return f[i]
      if (i in on) return 0
      on[i] = 1; best = 0
      for (k = 1; k <= no[i]; k++) { c = chain(out[i, k]); if (c > best) best = c }
      delete on[i]
      f[i] = sz[i] + best
      return f[i]
    }
    function before(a, b,   pa, pb, na, nb) {   # a ahead of b: the longer chain, then the lower id
      if (fa[a] != fa[b]) return fa[a] > fa[b]
      pa = a; sub(/[0-9]+$/, "", pa); pb = b; sub(/[0-9]+$/, "", pb)
      na = substr(a, length(pa) + 1); nb = substr(b, length(pb) + 1)
      if (pa == pb && na != "" && nb != "" && na + 0 != nb + 0) return na + 0 < nb + 0
      return at[a] < at[b]
    }
    $0 == SUBSEP "rows" { part = 1; next }
    $0 == SUBSEP "edges" { part = 2; next }
    $0 == SUBSEP "ids" { part = 3; next }
    part == 1 && $1 != "" && ($10 == "pending" || $10 == "active") {
      sz[$1] = 0; if (match($7, /^[0-9]+/)) sz[$1] = substr($7, RSTART, RLENGTH) + 0
      next
    }
    part == 2 && NF >= 2 && ($1 in sz) && ($2 in sz) && !(($1, $2) in seen) { seen[$1, $2] = 1; out[$1, ++no[$1]] = $2; next }
    part == 3 && $1 != "" { n++; id[n] = $1; at[$1] = n }
    END {
      for (k = 1; k <= n; k++) fa[id[k]] = chain(id[k])
      for (k = 2; k <= n; k++) {
        t = id[k]
        for (j = k - 1; j >= 1 && before(t, id[j]); j--) id[j + 1] = id[j]
        id[j + 1] = t
      }
      for (k = 1; k <= n; k++) print id[k]
    }'
}

# fill_started <plan> [<roster> <sid> <its writers>] -> FILL_STARTED, `<sid> <agent> <task> <at> <cores>` a place whose agent
# was never dispatched. Ends the place of a task landed or dropped and, given the roster, of an agent no writer at work there.
fill_started() {
  local who row at cores sid nm d re rows="" open=""
  FILL_STARTED="" FILL_STARTED_N=0
  [ -n "$1" ] && declare -F gate_places >/dev/null 2>&1 && gate_places "$1" && [ -n "$GATE_PLACES" ] || return 0
  d="$(fill_state_dir "$1")"; rows=$'\n'"$(units_rows "$1" 2>/dev/null)"
  [ -z "${2:-}" ] || open=$'\n'"$(fill_writers_open "$2" working <<< "$4")"$'\n'
  while IFS=$'\t' read -r who row at cores; do
    [ -n "$who" ] || continue
    sid="${who%%:*}" nm="${who#*:}"
    if _fill_dispatched "$d/roster-$sid.state" "$nm" "$at"; then
      # An agent this roster adopted is counted by its row.
      if [ "$sid" = "${3:-}" ]; then case "$open" in *$'\n'"$nm"$'\n'*) continue ;; esac
      else [ -n "${2:-}" ] && /usr/bin/grep -qF "|name=$nm|" "$2" 2>/dev/null || continue; fi
      gate_place_end "$who"; continue
    fi
    re=$'\n'"$row"$'\t([^\t]*\t){8}(landed|dropped)\t'
    if [[ $rows =~ $re ]]; then gate_place_end "$who"
    else FILL_STARTED="$FILL_STARTED$sid"$'\t'"$nm"$'\t'"$row"$'\t'"$at"$'\t'"$cores"$'\n' FILL_STARTED_N=$((FILL_STARTED_N + 1)); fi
  done <<< "$GATE_PLACES"
}
_fill_dispatched() {  # <roster> <agent> <since>
  [ -f "$1" ] && [ ! -L "$1" ] && awk -v n="$2" -v t="$3" -v p="roster-state/$ROSTER_SCHEMA_VERSION|" "$_ROSTER_OPEN_AWK"'
    { nm = _roster_live_name($0, "", p); gsub(/[^A-Za-z0-9._+-]/, "_", nm); if (nm == n && _roster_occupied_at($0) "" >= t "") f = 1 }
    END { exit !f }' "$1" 2>/dev/null
}
_fill_rows() {
  local s n r
  follow_rows "$@"; fill_started "$1"
  while IFS=$'\t' read -r s n r _; do
    [ -n "$n" ] && [ "$r" != "${2:-}" ] || continue
    FOLLOW_ROWS="$FOLLOW_ROWS$s"$'\t'"$n"$'\t'"$r"$'\t-\n' FOLLOW_WRITERS="$FOLLOW_WRITERS${FOLLOW_WRITERS:+, }$n (started, not dispatched)"
  done <<< "$FILL_STARTED"
}

# fill_start_free <plan> <task> <roster> <sid> <transcript> <hook dir> [<agent> [<at>]] -> 0 when one more writer may start, else
# 1 with each ground: FILL_WHY, `batch` or `room`, in FILL_SAID's words; FILL_BUDGET, the limit's, as lib/dispatch.sh `budget`
# takes it. Given <at> the agent takes its place, FILL_PLACED.
fill_start_free() {
  local d="${3%/*}" slot w open=0 cap src=person rows="" held="" s n r at="${7:+${8:-}}"
  FILL_WHY="" FILL_SAID="" FILL_BUDGET=() FILL_PLACED=""
  slot=("$3" "$d/sweeper-$4.state" "$4" "$d/stop-orders-$4.state" "$(bionic_need agents.sh live_stops && live_stops "$5")")
  w="$(roster_slot_writers "${slot[@]}")"
  fill_started "$1" "$3" "$4" "$w"
  cap="$(fill_cap "$1")"
  [ -z "$w" ] || { open="${w//[!$'\n']/}"; open=$((${#open} + 1)); }
  while IFS=$'\t' read -r s n r _; do
    [ -n "$n" ] || continue
    if [ -n "$2" ] && [ "$r" = "$2" ]; then held="$s:$n"; elif [ "$n" != "${7:-}" ]; then open=$((open + 1)) rows="$rows$n"$'\t'"$r"$'\t'"started, not dispatched"$'\n'; fi
  done <<< "$FILL_STARTED"
  gate_places "$1"; gate_name "$4" "${7:-}"
  case $'\n'"$GATE_PLACES" in *$'\n'"$GATE_NAME"$'\t'*) held="$GATE_NAME" ;; esac
  if [ -n "$cap" ] && [ "$open" -ge "$cap" ]; then
    at=""
    rows="$rows$(roster_slot_holders "${slot[@]}" | while IFS=$'\t' read -r nm st _; do
      [[ $'\n'$w$'\n' == *$'\n'"$nm"$'\n'* ]] || continue
      r="$(/usr/bin/grep -F "|name=$nm|" "$3" | /usr/bin/grep -o '|row=[^|]*' | tail -1)"; r="${r#*=}"
      printf '%s\t%s\t%s\n' "$nm" "${r:--}" "$st"
    done)"
    [ -n "$(budget_cap "$1")" ] || src=scale
    bionic_need refuse.sh refuse_shell_word
    FILL_BUDGET=("$cap" "$open" "$((open + 1))" "$rows" "$(refuse_shell_word "${6:-}/session-sweeper.sh")" "$(plan_budget_line "$1")" "$1" \
      "$src" "$(plan_frontmatter_get "$1" scale)" "${6:-}")
  fi
  if [ -z "$held" ]; then _fill_place_free "$1" "$2" "$3" "$4" "$w" "${7:-}" "$at"
  elif [ -n "$at" ]; then [ "$held" = "$GATE_NAME" ] || gate_place_as "$held" "$4" "$7"; fi
  [ -z "$FILL_WHY${FILL_BUDGET:-}" ]
}
# _fill_place_free <plan> <task> <roster> <sid> <writers> <agent> <at> -> FILL_WHY, FILL_SAID, FILL_PLACED. A lone writer
# has room, or a busy machine would stop the run.
_fill_place_free() {
  local n owed seen
  fill_ledger_live "$1" && bionic_need follow.sh follow_places || return 0
  gate_places "$1"; seen="=$GATE_PLACES"
  _fill_rows "$1" "$2"
  if [ -n "$2" ] && follow_places "$1" && [ "$FOLLOW_FREE" -eq 0 ]; then FILL_WHY=batch FILL_SAID="$(follow_places_said)"; return; fi
  [ -n "$FOLLOW_WRITERS$7" ] || return 0
  owed="$(fill_gate_owed "$1" "$3" "$4" <<< "$5")"
  # The dispatch wall refuses by name a task another agent has open.
  if [ -n "$7" ] && [ -z "$(fill_held_ids "$1" "$2")" ]; then
    n="$(gate_place "$4" "$6" "$2" "$1" "$7" "$owed" "${FOLLOW_WRITERS:-$seen}" 2>/dev/null)" && { FILL_PLACED="$4:$6"; return; }
  else [ -n "$FOLLOW_WRITERS" ] || return 0; n="$(gate_room --plan "$1" --owed "$owed" 2>/dev/null)" && return; fi
  n="${n// /|}" FILL_WHY=room
  FILL_SAID="no room for one more writer: $(line_field "$n" busy) of $(line_field "$n" cores) cores are in use, $(line_field "$n" promised) promised to what is open and does not show yet, $(line_field "$n" held) held back and $(line_field "$n" free) free, where it needs $(line_field "$n" needs); the share is $(gate_share)%; tests in line have waited $(line_field "$n" waited) s, those running have run $(line_field "$n" ran) s, and none starts while the wait is the longer; at work: $FOLLOW_WRITERS${FOLLOW_LEFT:+; ended, holding no room: $FOLLOW_LEFT}"
}

fill_writers_open() {
  local f="${1:-}" nm all="" re
  { [ ! -f "$f" ] || [ -L "$f" ] || ! all="$(<"$f")"; } 2>/dev/null
  if declare -F roster_writer_names >/dev/null 2>&1; then roster_writer_names "$f" "${2:-}"; else cat; fi | while IFS= read -r nm; do
    [ -n "$nm" ] || continue
    re="\|name=$nm\|[^"$'\n'"]*\|landed="
    ! [[ "$all" =~ $re ]] || ! roster_landed "$f" "$nm" >/dev/null || continue
    printf '%s\n' "$nm"
  done
}

# fill_gate_width <open> <owed> <ready writers> [<cap>]: with no writer at work the first ready row is a yes, unasked.
fill_gate_width() {
  local open="${1:-0}" owed="${2:-0}" want="${3:-0}" cap="${4:-}" k=0
  case "$open" in ''|*[!0-9]*) open=0 ;; esac
  case "$want" in ''|*[!0-9]*) want=0 ;; esac
  case "$cap" in *[!0-9]*) cap="" ;; esac
  if declare -F gate_room >/dev/null 2>&1; then
    fill_started "$_FILL_ORDER_PLAN"
    while [ "$k" -lt "$((want ? want : 1))" ]; do
      if [ -n "$cap" ] && [ $((open + FILL_STARTED_N + k)) -ge "$cap" ]; then break; fi
      [ "$k" -lt "${FOLLOW_FREE:-99999}" ] || break
      { [ "$want" -gt 0 ] && [ "$k" -eq 0 ] && [ -z "${FOLLOW_WRITERS:-}" ] && bionic_need follow.sh follow_rows \
          && _fill_rows "$_FILL_ORDER_PLAN" && [ -z "$FOLLOW_WRITERS" ]; } \
        || { ! bionic_need resources.sh _res_busy_once || _res_busy_once
             gate_room --plan "$_FILL_ORDER_PLAN" --owed "$owed" --owed "$k" >/dev/null 2>&1; } || break
      k=$((k + 1))
    done
  fi
  printf '%s' "$((open + k))"
}

# fill_cap <plan> -> a person's writer cap (lib/run.sh `budget_cap`), else the scale's writers cell, else nothing.
fill_cap() {
  local c='' scale
  if declare -F budget_cap >/dev/null 2>&1; then
    c="$(budget_cap "${1:-}" 2>/dev/null)"; c="${c#writers=}"
  elif declare -F budget_field >/dev/null 2>&1 && declare -F plan_budget_line >/dev/null 2>&1; then
    c="$(budget_field "$(plan_budget_line "${1:-}")" writers)"
  fi
  case "$c" in ''|*[!0-9]*) c="" ;; esac
  if [ -z "$c" ] && declare -F plan_frontmatter_get >/dev/null 2>&1; then
    bionic_need scale.sh scale_cell || :
    if declare -F scale_cell >/dev/null 2>&1; then
      scale="$(plan_frontmatter_get "${1:-}" scale 2>/dev/null)"
      c="$(scale_cell "$scale" writers 2>/dev/null)" || c=""
      case "$c" in ''|*[!0-9]*) c="" ;; esac
    fi
  fi
  printf '%s' "$c"
}

fill_gate_owed() {
  local nm who=()
  nm="$(</dev/stdin)"; fill_started "$1" "$2" "$3" "$nm"
  while IFS= read -r nm; do who+=("$3:$nm"); done < <(fill_writers_open "$2" working <<< "$nm")
  gate_owed ${who[@]+"${who[@]}"}
}

# fill_ready_tagged <plan> [all] -> every ready id as `<id><TAB>w`, `r` or `o` (the orchestrator's), for the stop wall; the
# writers stop at the batch's last place, unless `all`.
fill_ready_tagged() {
  local plan="${1:-}" rows l held=1 n=99999
  fill_ledger_live "$plan" || return 0
  fill_order_open "$plan" >/dev/null && return 0
  rows="$(units_memoised "$plan" _fill_ready_rows "$plan" 99999 tagged)"
  case "$rows" in *$'\t'[wr]*) ! _fill_held "$plan" || held=0 ;; esac
  case "${2:-}$held$rows" in 1*$'\t'w*) ! fill_places "$plan" || n="$FOLLOW_FREE" ;; esac
  while IFS= read -r l; do
    case "$l" in '') continue ;; *$'\t'w) n=$((n - 1)); [ "$n" -ge 0 ] || continue ;; esac
    case "$held$l" in 0*[wr]) ;; *) printf '%s\n' "$l" ;; esac
  done <<< "$rows"
}

# fill_ready_ids <plan> -> every ready id, the orchestrator's rows too.
fill_ready_ids() {
  local id
  while IFS=$'\t' read -r id _; do printf '%s\n' "$id"; done < <(fill_ready_tagged "${1:-}" all)
}

# fill_rooms <plan> -> ` <id>=w ` per task that needs a writer's place and room, ` <id>=r ` per one that only reads: its
# kind, never its free-text agent cell, is read-only, and its Files write no head.
fill_rooms() {
  [ -z "${1:-}" ] || [ "$1" != "$_FILL_ROOMS_PLAN" ] || { printf '%s' "$_FILL_ROOMS"; return 0; }
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' -v ro="$(units_kinds slot readonly)" "$(_units_files_awk)"'
    BEGIN { m = split(ro, r, " "); for (i = 1; i <= m; i++) rk[r[i]] = 1 }
    $1 != "" { printf " %s=%s ", $1, ((($3 in rk) && !writes_head($9)) ? "r" : "w") }'
}

# fill_takes_room <plan> <task> <role> -> 0 when an agent needs a writer's place and room: by its task, or by its role
# where <plan>, read once a shell, holds none.
fill_takes_room() {
  if [ -n "${2:-}" ]; then
    [ "$1" = "$_FILL_ROOMS_PLAN" ] || { _FILL_ROOMS="$(fill_rooms "$1" </dev/null)"; _FILL_ROOMS_PLAN="$1"; }
    case "$_FILL_ROOMS" in *" $2=w "*) return 0 ;; *" $2=r "*) return 1 ;; esac
  fi
  ! role_is_readonly "${3:-}"
}

# fill_name <roster> <task id> -> the id, or the first `<id>-r<n>` no row of this session's roster carries: a
# closed row's name is spent too, as the dispatch wall reads names.
fill_name() {
  local f="$1" id="$2" n=2 cand
  [ -n "$id" ] || return 0
  if [ ! -f "$f" ] || [ -L "$f" ] || ! grep -qF "|name=${id}|" "$f" 2>/dev/null; then
    printf '%s' "$id"; return 0
  fi
  # Bounded; past it the id comes back and the dispatch wall refuses it by name.
  while [ "$n" -le 99 ]; do
    cand="${id}-r${n}"
    grep -qF "|name=${cand}|" "$f" 2>/dev/null || { printf '%s' "$cand"; return 0; }
    n=$((n + 1))
  done
  printf '%s' "$id"
}

# fill_row_launched <id> <names>: a name is the id, or `<prefix>-<id>`, with or without fill_name's `-r<n>`;
# whole dash tokens only. The Agent call's name, never its prompt.
fill_row_launched() {  # <task id> <names, comma-joined> -> 0 launched · 1 not
  local id="${1:-}" names="${2:-}" n base
  local -a list
  [ -n "$id" ] && [ -n "$names" ] || return 1
  IFS=, read -r -a list <<< "$names"
  for n in "${list[@]}"; do
    base="$n"
    case "$base" in
      *-r[0-9]*) case "${base##*-r}" in ''|*[!0-9]*) : ;; *) base="${base%-r*}" ;; esac ;;
    esac
    [ "$base" = "$id" ] && return 0
    case "$base" in *"-$id") return 0 ;; esac
  done
  return 1
}

# fill_launched_rows: a brief's `Row:` binds a dispatch to a row whatever the agent's name. No roster, a symlink
# or no names: the names as given.
fill_launched_rows() {  # <roster> <session id> <names, comma-joined> -> the names, row= first
  local roster="${1:-}" sid="${2:-}" names="${3:-}"
  [ -n "$names" ] && [ -n "$roster" ] && [ -f "$roster" ] && [ ! -L "$roster" ] \
    || { printf '%s' "$names"; return 0; }
  awk -F'|' -v sid="$sid" -v names="$names" '
    $1 == "roster-state/v1" {
      split("", kv)
      for (i = 2; i <= NF; i++) { e = index($i, "="); if (e > 1) { k = substr($i, 1, e - 1); if (!(k in kv)) kv[k] = substr($i, e + 1) } }
      if (kv["name"] == "" || (kv["session"] != "" && kv["session"] != sid)) next
      row[kv["name"]] = kv["row"]
    }
    END {
      n = split(names, nm, ","); out = ""
      for (i = 1; i <= n; i++) {
        v = ((nm[i] in row) && row[nm[i]] != "") ? row[nm[i]] : nm[i]
        out = out (i > 1 ? "," : "") v
      }
      printf "%s", out
    }' "$roster" 2>/dev/null || printf '%s' "$names"
}

# fill_roster_walk <state dir> [<skip sid>] -> sid TAB roster TAB ack ledger, per regular, unlinked
# `roster-<sid>.state`, its `sweeper-<sid>.state` beside it or empty. An unreadable roster is named on stderr and
# holds nothing. A row any roster holds open is never offered.
fill_roster_walk() {
  local d="${1:-}" skip="${2:-}" rf sid led
  [ -n "$d" ] && [ -d "$d" ] || return 0
  for rf in "$d"/roster-*.state; do
    [ -f "$rf" ] && [ ! -L "$rf" ] || continue
    sid="${rf##*/}"; sid="${sid#roster-}"; sid="${sid%.state}"
    [ -n "$sid" ] || continue
    [ -n "$skip" ] && [ "$sid" = "$skip" ] && continue
    if [ ! -r "$rf" ]; then
      printf 'bionic: note: %s cannot be read — it is counted as holding no row\n' "$rf" >&2
      continue
    fi
    led="$d/sweeper-${sid}.state"
    { [ -f "$led" ] && [ ! -L "$led" ]; } || led=""
    printf '%s\t%s\t%s\n' "$sid" "$rf" "$led"
  done
  return 0
}

# adopt_cross_acks <state dir> -> `<name> TAB <at> TAB <ids> TAB <sid>` per ack in any ledger, since another
# session often takes the ack; <ids> is empty, `=<id>` when every row of the name has that id, else `*`.
# adopt_acked_elsewhere closes a row only on an empty or its own <ids>.
adopt_cross_acks() {  # <state dir> -> one line per ack in any ledger of the root
  local d="$1" l
  for l in "$d"/sweeper-*.state; do
    [ -f "$l" ] && [ ! -L "$l" ] || continue
    /usr/bin/grep -q '|event=ack|' "$l" 2>/dev/null || continue
    printf '%s\n' "$l"
  done | awk "$_LINE_FIELDS_AWK"'
    {
      led = $0; sid = led; sub(/^.*\/sweeper-/, "", sid); sub(/\.state$/, "", sid)
      ros = led; sub(/sweeper-[^\/]*$/, "roster-" sid ".state", ros)
      split("", ids); split("", nids); split("", noid)
      while ((getline line < ros) > 0) {
        if (index(line, "roster-state/") != 1) continue
        nm = line_kv_of(line, "name"); if (nm == "") continue
        id = line_kv_of(line, "agent_id")
        if (id == "") { noid[nm] = 1; continue }
        if (!((nm SUBSEP id) in ids)) { ids[nm SUBSEP id] = 1; nids[nm]++; one[nm] = id }
      }
      close(ros)
      while ((getline line < led) > 0) {
        if (index(line, "sweeper-ledger/v1|") != 1 || line_kv_of(line, "event") != "ack") continue
        nm = line_kv_of(line, "name"); at = line_kv_of(line, "at"); if (nm == "" || at == "") continue
        sig = ""
        if ((nm in noid) || (nm in nids)) sig = ((nm in noid) || nids[nm] != 1) ? "*" : "=" one[nm]
        printf "%s\t%s\t%s\t%s\n", nm, at, sig, sid
      }
      close(led)
    }' 2>/dev/null
}

adopt_acked_elsewhere() {  # <cross acks> <origin sid> <name> <id> <launched ISO> -> 0 closed by an ack, 1 not
  [ -n "$1" ] && [ -n "$4" ] || return 1
  printf '%s\n' "$1" | awk -F'\t' -v o="$2" -v n="$3" -v id="$4" -v l="$5" '
    function ok(s) { return (s ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/) }
    $1 == n && $4 != o && ($3 == "" || $3 == "=" id) && ok($2) && ok(l) && $2 > l { f = 1 }
    END { exit !f }'
}

# The one closure rule, which the hold and adopt both ask of a row its roster reads open.
#   roster_closure_begin <state dir> [<live ids> [<window s> [<now epoch>]]]: the acks of every ledger, and the
#     live ids, window and clock, each read when needed and not given; a session is live to itself.
#   roster_row_open <sid> <name> <agent id> <launched ISO> [<row plan>] -> 0 open · 1 closed · 2 neither;
#     ROSTER_ROW_WHY is `swept`, `plan-closed` or `acked` on 1, the plan's path on 2. Swept: the session is dead
#     and all its state files older than the sweep's window (both, since a `/clear` leaves its predecessor
#     dead with the freshest roster). 2: the row's plan cannot be read. Acked: in another session after the
#     launch. A fact this process cannot read is never guessed.
_RRO_DIR=""; _RRO_ROOT=""; _RRO_XACKS=""; _RRO_LIVE=""; _RRO_LIVE_READ=no; _RRO_WINDOW=""; _RRO_NOW=""
_RRO_SWEPT="|"; _RRO_KEPT="|"; _RRO_PLAN=""; _RRO_PLAN_RC=""
roster_closure_begin() {
  _RRO_DIR="${1:-}"; _RRO_ROOT="${_RRO_DIR%/.bionic/tmp}"
  _RRO_XACKS=""; [ -n "$_RRO_DIR" ] && _RRO_XACKS="$(adopt_cross_acks "$_RRO_DIR")"
  _RRO_LIVE=""; _RRO_LIVE_READ=no; [ $# -ge 2 ] && { _RRO_LIVE="$2"; _RRO_LIVE_READ=yes; }
  _RRO_WINDOW="${3:-}"; _RRO_NOW="${4:-}"
  _RRO_SWEPT="|"; _RRO_KEPT="|"; _RRO_PLAN=""; _RRO_PLAN_RC=""
  return 0
}

_rro_window() {  # -> the sweep's window in seconds: the poker's own interval, read as `sweep --window` reads it
  local w=""
  if declare -F poker_interval_seconds >/dev/null 2>&1; then
    w="$(poker_interval_seconds 2>/dev/null)"
    case "$w" in ''|*[!0-9]*) w="$(parse_seconds "${POKER_INTERVAL_DEFAULT:-20m}" 2>/dev/null)" ;; esac
  elif declare -F patrol_interval >/dev/null 2>&1; then
    w="$(patrol_interval "$_RRO_ROOT" 2>/dev/null)"; w="${w%% *}"
  fi
  case "$w" in ''|*[!0-9]*) w=1200 ;; esac
  printf '%s' "$w"
}

_rro_swept() {  # <sid> -> 0 dead and sweepable, 1 not (or not readable here)
  local s="${1:-}" f mt newest=0
  [ -n "$s" ] || return 1
  case "$_RRO_KEPT" in *"|$s|"*) return 1 ;; esac
  case "$_RRO_SWEPT" in *"|$s|"*) return 0 ;; esac
  declare -F patrol_session_state_files >/dev/null 2>&1 || return 1
  if [ "$_RRO_LIVE_READ" != yes ]; then
    declare -F patrol_live_session_ids >/dev/null 2>&1 || return 1
    _RRO_LIVE="$(patrol_live_session_ids)"
    [ -z "${CLAUDE_CODE_SESSION_ID:-}" ] || _RRO_LIVE="${_RRO_LIVE}${_RRO_LIVE:+
}${CLAUDE_CODE_SESSION_ID}"
    _RRO_LIVE_READ=yes
  fi
  case "
$_RRO_LIVE
" in
    *"
$s
"*) _RRO_KEPT="${_RRO_KEPT}$s|"; return 1 ;;
  esac
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    mt="$(file_mtime "$f")"
    case "$mt" in ''|*[!0-9]*) continue ;; esac
    [ "$mt" -gt "$newest" ] && newest="$mt"
  done <<RRO_FILES
$(patrol_session_state_files "$_RRO_ROOT" "$s")
RRO_FILES
  if [ "$newest" -gt 0 ]; then
    [ -n "$_RRO_WINDOW" ] || _RRO_WINDOW="$(_rro_window)"
    [ -n "$_RRO_NOW" ] || _RRO_NOW="$(date +%s)"
    if [ $(( _RRO_NOW - newest )) -lt "$_RRO_WINDOW" ]; then _RRO_KEPT="${_RRO_KEPT}$s|"; return 1; fi
  fi
  _RRO_SWEPT="${_RRO_SWEPT}$s|"
  return 0
}

roster_row_open() {  # <sid> <name> <agent id> <launched ISO> [<row plan>] -> 0 open · 1 closed · 2 neither
  local rs="${1:-}" rn="${2:-}" ri="${3:-}" rl="${4:-}" rp="${5:-}"
  ROSTER_ROW_WHY=""
  if _rro_swept "$rs"; then ROSTER_ROW_WHY=swept; return 1; fi
  if [ -n "$rp" ] && [ "$rp" != none ]; then
    case "$rp" in /*) ;; *) rp="$_RRO_ROOT/$rp" ;; esac
    if [ "$rp" != "$_RRO_PLAN" ]; then
      _RRO_PLAN="$rp"; _RRO_PLAN_RC=0
      if declare -F plan_unreadable >/dev/null 2>&1 && plan_unreadable "$rp" >/dev/null; then _RRO_PLAN_RC=2
      elif [ -f "$rp" ] && declare -F run_open >/dev/null 2>&1 && ! run_open "$rp"; then _RRO_PLAN_RC=1
      fi
    fi
    case "$_RRO_PLAN_RC" in
      2) ROSTER_ROW_WHY="$rp"; return 2 ;;
      1) ROSTER_ROW_WHY=plan-closed; return 1 ;;
    esac
  fi
  if adopt_acked_elsewhere "$_RRO_XACKS" "$rs" "$rn" "$ri" "$rl"; then ROSTER_ROW_WHY=acked; return 1; fi
  return 0
}

# fill_open_agents <roster> <ack ledger> [<sid>] -> name TAB ENDED state per open agent, for the tick and the whole run.
# Only an ack closes one.
fill_open_agents() {
  { [ -f "${1:-}" ] && [ ! -L "$1" ] && [ -r "$1" ]; } || return 0
  FILL_OA_F="$1" FILL_OA_L="${2:-}" awk -v sid="${3:-}" -v rpfx="roster-state/$ROSTER_SCHEMA_VERSION|" "$_ROSTER_OPEN_AWK"'
    BEGIN {
      f = ENVIRON["FILL_OA_F"]; n = split(_roster_open_of(f, ENVIRON["FILL_OA_L"], sid, rpfx), o, "\n")
      while ((getline line < f) > 0) roster_ended(line)
      for (i = 1; i < n; i++) printf "%s\t%s\n", o[i], ENDED[o[i]]
    }' </dev/null 2>/dev/null
}

# fill_state_dir <plan> -> the `.bionic/tmp` nearest above the plan, or nothing.
fill_state_dir() {
  local d="${1:-}"
  [ -n "$d" ] || return 0
  case "$d" in /*) ;; *) d="$PWD/$d" ;; esac
  d="${d%/*}"
  while [ -n "$d" ]; do
    [ -d "$d/.bionic/tmp" ] && { printf '%s/.bionic/tmp' "$d"; return 0; }
    d="${d%/*}"
  done
  return 0
}

# _fill_plan_key <plan path> <project root> -> the path with its directory resolved, for comparing
_fill_plan_key() {
  local p="${1:-}" dir
  [ -n "$p" ] || return 0
  case "$p" in /*) ;; *) p="${2:-$PWD}/$p" ;; esac
  dir="$(cd "${p%/*}" 2>/dev/null && pwd -P)" || { printf '%s' "$p"; return 0; }
  printf '%s/%s' "$dir" "${p##*/}"
}

# fill_roster_holds <state dir> [<plan>] -> sid TAB name TAB row TAB end TAB role TAB bound per name a roster holds open,
# less those roster_row_open closes: <row> is the latest `row=`, else the name; <end> its ENDED state, <role> its
# `subagent_type=`, else `-`; <bound> that `row=` alone. Given <plan>, only names dispatched under it.
fill_roster_holds() {
  local d="${1:-}" plan="${2:-}" root pkey="" sid rf led open name id launched hasplan rplan row rpa end role
  local lastraw="" lastkey=""
  [ -n "$d" ] && declare -F roster_open_names >/dev/null 2>&1 || return 0
  root="${d%/.bionic/tmp}"
  [ -z "$plan" ] || pkey="$(_fill_plan_key "$plan" "$root")"
  roster_closure_begin "$d"
  while IFS=$'\t' read -r sid rf led; do
    [ -n "$sid" ] || continue
    open="$(fill_open_agents "$rf" "$led")"
    [ -n "$open" ] || continue
    while IFS='|' read -r name id launched hasplan rplan row end role; do
      [ -n "$name" ] || continue
      if [ -n "$pkey" ]; then
        [ "$hasplan" = 1 ] && [ -n "$rplan" ] && [ "$rplan" != none ] || continue
        [ "$rplan" = "$lastraw" ] || { lastraw="$rplan"; lastkey="$(_fill_plan_key "$rplan" "$root")"; }
        [ "$lastkey" = "$pkey" ] || continue
      fi
      rpa=""; [ "$hasplan" = 1 ] && rpa="$rplan"
      roster_row_open "$sid" "$name" "$id" "$launched" "$rpa" || { [ $? -eq 1 ] && continue; }
      printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$sid" "$name" "${row:-$name}" "${end:--}" "${role:--}" "$row"
    done <<FILL_HOLD_ROWS
$(FILL_HOLD_OPEN="$open" awk -F'|' '
  BEGIN { n = split(ENVIRON["FILL_HOLD_OPEN"], o, "\n"); for (i = 1; i <= n; i++) if (split(o[i], q, "\t")) isopen[q[1]] = q[2] }
  $1 ~ /^roster-state\// {
    split("", kv)
    for (i = 2; i <= NF; i++) { e = index($i, "="); if (e > 1) kv[substr($i, 1, e - 1)] = substr($i, e + 1) }
    nm = kv["name"]; if (nm == "" || !(nm in isopen)) next
    if (!(nm in seen)) { seen[nm] = 1; order[++cnt] = nm }
    if (kv["launched_at"] != "") la[nm] = kv["launched_at"]
    if ("plan" in kv) { hp[nm] = 1; pl[nm] = kv["plan"] }
    if ("row" in kv) rw[nm] = kv["row"]
    if (kv["subagent_type"] != "") ty[nm] = kv["subagent_type"]
    if (kv["status"] == "identified" || kv["status"] == "confirmed") if (kv["agent_id"] != "") id[nm] = kv["agent_id"]
  }
  END { for (i = 1; i <= cnt; i++) { nm = order[i]; printf "%s|%s|%s|%s|%s|%s|%s|%s\n", nm, id[nm], la[nm], hp[nm], pl[nm], rw[nm], isopen[nm], ty[nm] } }
' "$rf" 2>/dev/null)
FILL_HOLD_ROWS
  done <<FILL_HOLD_WALK
$(fill_roster_walk "$d")
FILL_HOLD_WALK
  return 0
}

fill_plan_holds() {
  local d
  if [ "${1:-}" != "$_FILL_HOLDS_PLAN" ] || [ -z "$1" ]; then
    d="$(fill_state_dir "$1")"; [ -n "$d" ] || return 0
    [ "${2:-}" = keep ] || { fill_roster_holds "$d" "$1"; return; }
    _FILL_HOLDS="$(fill_roster_holds "$d" "$1")"; _FILL_HOLDS_PLAN="$1"
  fi
  [ -n "${2:-}" ] || printf '%s\n' "$_FILL_HOLDS"
}

# fill_integrate_ids <plan> -> the ids, space-joined, of the rows whose kind is `integrate`, in table order.
fill_integrate_ids() {
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' '$3 == "integrate" { printf "%s%s", (n++ ? " " : ""), $1 }'
}

# fill_merge_hold <plan> -> rc 0, printing the ask's title, while `hold:merge` is open on the run's register, read
# through lib/owed.sh; no run, no root or no owed.sh holds nothing.
fill_merge_hold() {
  local plan="${1:-}" root t
  if [ -n "$plan" ] && [ "${_FILL_MH_PLAN:-}" = "$plan" ]; then [ "$_FILL_MH_RC" = 0 ] && printf '%s\n' "$_FILL_MH"; return; fi
  [ -n "$plan" ] && declare -F owed_list_plan >/dev/null 2>&1 || return 1
  root="$(project_root "${plan%/*}" 2>/dev/null)" && [ -n "$root" ] || return 1
  t="$(owed_list_plan "$plan" "$root" 2>/dev/null | awk -F'\t' '$1 == "hold:merge" { print $3; f = 1; exit } END { exit !f }')" || return 1
  printf '%s\n' "$t"
}
# fill_merge_hold_keep <plan>: asks once and keeps it for this shell; only for a command that writes no hold.
fill_merge_hold_keep() {
  [ -n "${1:-}" ] && [ "${_FILL_MH_PLAN:-}" != "$1" ] || return 0
  _FILL_MH_RC=1; _FILL_MH="$(fill_merge_hold "$1")" && _FILL_MH_RC=0
  _FILL_MH_PLAN="$1"
}

# fill_held_ids <plan> <ids> -> id TAB name TAB sid, the first holding name, for each id a roster holds open.
fill_held_ids() {
  local plan="${1:-}" ids="${2:-}" holds id sid name row
  [ -n "$plan" ] && [ -n "$ids" ] || return 0
  holds="$(fill_plan_holds "$plan")"
  [ -n "$holds" ] || return 0
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    while IFS=$'\t' read -r sid name row _; do
      [ -n "$sid" ] || continue
      fill_row_launched "$id" "$row" && { printf '%s\t%s\t%s\n' "$id" "$name" "$sid"; break; }
    done <<FILL_HELD_HOLDS
$holds
FILL_HELD_HOLDS
  done <<FILL_HELD_IDS
$ids
FILL_HELD_IDS
  return 0
}
