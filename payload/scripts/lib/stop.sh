#!/bin/bash
# payload/scripts/lib/stop.sh — the turn-end verdicts hooks/stop.sh runs through lib/fold.sh, one function each
# (stop_context_spend, stop_landing_gate, stop_patrol_duties, stop_patrol_revive), and the TaskStop guard. A verdict
# stages with fold_block and returns 2, with fold_advise and returns 1, or returns 0; it never exits or renders. They
# share one shell, so each value they assign is local. Each takes the event name and reads the caller's one
# bionic_context. A session that never engaged canonical-sdlc sees nothing, and an unbound session's plan is announced
# and never acted on. Sourced, silent at source. bash 3.2.
#
# [WALL: tests/stop.test.sh]
# [WALL: tests/context-spend.test.sh]
# [WALL: tests/landing-gate.test.sh]
# [WALL: tests/patrol-duties-gate.test.sh]
# [WALL: tests/patrol-revive.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# A library loads unless the caller has it; one needed with `|| :` is soft.
bionic_need time.sh _time_epoch || :
bionic_need fold.sh bionic_fold
bionic_need resources.sh _res_used_pct
bionic_need root.sh audit_path

# The unbound advisory, said once per process: the verdicts share one turn end.
bionic_need run.sh run_unbound_advisory
stop_unbound_advise() {  # <plan> -> 0 staged · 1 already said in this process
  [ -z "${_STOP_UNBOUND_SAID:-}" ] || return 1
  _STOP_UNBOUND_SAID=1
  fold_advise "$(run_unbound_advisory "${1:-}")"
}

bionic_need units.sh units_rows
bionic_need fill.sh fill_ready_set

stop_facts_load() {  # -> always 0
  [ -z "${_STOP_FACTS_DONE:-}" ] || return 0
  _STOP_FACTS_DONE=1
  [ "${BIONIC_RUN_WORD:-}" = bound-open ] && [ -n "${BIONIC_RUN_PLAN:-}" ] || return 0
  fill_facts_load "$BIONIC_RUN_PLAN" >/dev/null 2>&1 || :
}

bionic_need patrol.sh tick_digest_path
bionic_need owed.sh owed_send || :

# The hook's directory, once and without a fork: _ABS is `cd && pwd`'s answer, empty when it cannot be entered;
# _RAW is dirname's.
_stop_hook_dirname() {  # -> _STOP_HOOK_DIR_RAW, dirname "$0" without the fork
  case "$0" in
    */*) _STOP_HOOK_DIR_RAW="${0%/*}"; [ -n "$_STOP_HOOK_DIR_RAW" ] || _STOP_HOOK_DIR_RAW="/" ;;
    *)   _STOP_HOOK_DIR_RAW="." ;;
  esac
}
_stop_hook_dirname
_STOP_HOOK_DIR_ABS="$(cd "$_STOP_HOOK_DIR_RAW" 2>/dev/null && pwd)"

# At column zero: tests extract swept_marker_write() and SWEPT_SCHEMA= with ^-anchored patterns.
SWEPT_SCHEMA="landing-swept/v1"
# hooks/dispatch-preflight.sh's roster version, copied.
ROSTER_VERSION="v1"

# The one writer of a landing-swept/v1 marker, here so a copy of this file carries it.
swept_marker_write() {  # <roster file> <at> <session> <name> <agent id> <state> -> 0/1
  local f="$1" at="$2" sid="$3" name="$4" aid="$5" state="$6"
  [ -n "$f" ] || return 1
  printf '%s|at=%s|session=%s|name=%s|agent_id=%s|state=%s\n' \
    "$SWEPT_SCHEMA" "$at" "$sid" "$name" "$aid" "$state" >> "$f" 2>/dev/null
  return 0
}

# worktree_for_row lowercases the name; on a case-sensitive filesystem the scan by lowercased basename finds the tree.
_lg_worktree_for_name() {  # <repo> <row name> -> abs worktree path on stdout, or nothing
  local repo="$1" name="$2" cand d base lc
  if declare -f worktree_for_row >/dev/null 2>&1; then
    cand=$(worktree_for_row "$repo" "$name" 2>/dev/null)
    if [ -n "$cand" ] && [ -d "$cand" ]; then printf '%s' "$cand"; return 0; fi
  fi
  lc=$(printf '%s' "${name#W-}" | tr '[:upper:]' '[:lower:]')
  [ -n "$lc" ] && [ -d "$repo/.worktrees" ] || return 1
  for d in "$repo"/.worktrees/*/; do
    [ -d "$d" ] || continue
    base=$(basename "$d")
    if [ "$(printf '%s' "$base" | tr '[:upper:]' '[:lower:]')" = "$lc" ]; then
      printf '%s' "${d%/}"
      return 0
    fi
  done
  return 1
}

# The `## Tasks` row whose worktree cell names this tree, by basename, case-folded, as `_eg_row_for_worktree`
# (lib/walls.sh) matches it. A cell naming no commit declares no origin; two rows naming the tree return 3.
_lg_row_for_tree() {  # <plan> <tree basename> -> assigns _LG_ROW_ID, _LG_ROW_BASE; 3 = collision
  local _plan="${1:-}" _want="${2:-}" _rows _line _cell
  _LG_ROW_ID=""; _LG_ROW_BASE=""
  [ -n "$_plan" ] && [ -n "$_want" ] || return 0
  declare -F units_rows >/dev/null 2>&1 || return 0
  _rows="$(units_rows "$_plan" 2>/dev/null)" || return 0
  _want="$(printf '%s' "$_want" | tr '[:upper:]' '[:lower:]')"
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    _cell="$(units_field "$_line" worktree)"
    [ -n "$_cell" ] || continue
    _cell="${_cell%/}"
    _cell="${_cell##*/}"
    [ "$(printf '%s' "$_cell" | tr '[:upper:]' '[:lower:]')" = "$_want" ] || continue
    if [ -n "$_LG_ROW_ID" ]; then
      _LG_ROW_ID=""; _LG_ROW_BASE=""
      return 3
    fi
    _LG_ROW_ID="$(units_field "$_line" id)"
    _LG_ROW_BASE="$(units_field "$_line" base)"
    case "$_LG_ROW_BASE" in *[A-Za-z0-9]*) ;; *) _LG_ROW_BASE="" ;; esac
  done <<< "$_rows"
  return 0
}

_lg_path_declared() {  # <diff path> <comma-joined declared files>
  local p="$1" list="$2" old_ifs entry
  old_ifs="$IFS"; IFS=','; set -f
  # shellcheck disable=SC2086
  set -- $list
  set +f; IFS="$old_ifs"
  for entry in "$@"; do
    entry="${entry%/}"
    entry="${entry#./}"
    [ -n "$entry" ] || continue
    [ "$p" = "$entry" ] && return 0
    case "$p" in "$entry"/*) return 0 ;; esac
  done
  return 1
}

# The bodies sit at column zero: a heredoc's terminator must be its line alone.

# ─── stop_context_spend ───
#
# One context-spend line per SDLC step boundary to `audit_path`; the state holds the step's start. It never refuses
# and never writes stdout, where a Stop hook's answer goes.
stop_context_spend() {  # <event> -> 0 nothing · 1 advisory · 2 block
  local _ev="${1:-}" _adv=0
  local TRANSCRIPT PLAN STEP _row MODEL OCCUPIED STATE_DIR STATE
  local s_plan s_sess s_step s_occ DELTA LINE AUDIT_FILE

  case "$_ev" in ""|Stop) : ;; *) return 0 ;; esac

  TRANSCRIPT=$(bionic_jq .transcript_path)
  [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ] || return 0

[ "$BIONIC_ENGAGED" = 1 ] || return "$_adv"

PLAN="$BIONIC_RUN_PLAN"
case "$BIONIC_RUN_WORD" in
  bound-open) : ;;
  fallback)
    stop_unbound_advise "$PLAN" && _adv=1
    return "$_adv"
    ;;
  bound-closed)
    fold_advise "context-spend: bound plan closed — $PLAN; this session has no open run"; _adv=1
    return "$_adv"
    ;;
  bound-unreadable)
    # Named, never "no open run"; patrol-duties holds the turn for it.
    fold_advise "context-spend: bound plan unreadable — $PLAN"; _adv=1
    return "$_adv"
    ;;
  none|*)
    return "$_adv"
    ;;
esac
[ -n "$PLAN" ] && [ -f "$PLAN" ] || return "$_adv"

stop_facts_load
STEP="$(_fill_current_field "$PLAN")"
[ -n "$STEP" ] || return "$_adv"

# The last assistant usage in a bounded tail, as model<TAB>occupied.
_row=$(tail -n 400 "$TRANSCRIPT" 2>/dev/null | jq -Rr '
  fromjson? | select(.type == "assistant") | .message | select(.usage != null) |
  [(.model // "unknown"),
   ((.usage.input_tokens // 0) + (.usage.cache_creation_input_tokens // 0) + (.usage.cache_read_input_tokens // 0))] | @tsv
' 2>/dev/null) || _row=""
_row="${_row##*$'\n'}"
[ -n "$_row" ] || return "$_adv"
MODEL=${_row%	*}
OCCUPIED=${_row##*	}
case "$OCCUPIED" in ''|*[!0-9]*) return "$_adv" ;; esac
[ "$OCCUPIED" -gt 0 ] || return "$_adv"

STATE_DIR="$BIONIC_ROOT/.bionic/tmp"
STATE="$STATE_DIR/context-spend.state"
mkdir -p "$STATE_DIR" 2>/dev/null || return "$_adv"

s_plan=""; s_sess=""; s_step=""; s_occ=""
if [ -f "$STATE" ]; then
  IFS='	' read -r s_plan s_sess s_step s_occ < "$STATE" 2>/dev/null || true
fi

# First seen, or a new plan or session: seed silently, so two sessions never diff against each other's occupancy.
if [ "$s_plan" != "$PLAN" ] || [ "$s_sess" != "$BIONIC_SID" ] || [ -z "$s_step" ]; then
  printf '%s\t%s\t%s\t%s\n' "$PLAN" "$BIONIC_SID" "$STEP" "$OCCUPIED" > "$STATE" 2>/dev/null || true
  return "$_adv"
fi

# Same step: the state keeps the step's start, so the delta spans the whole step.
[ "$s_step" = "$STEP" ] && return "$_adv"

case "$s_occ" in ''|*[!0-9]*) s_occ="$OCCUPIED" ;; esac
DELTA=$((OCCUPIED - s_occ))
if [ "$DELTA" -ge 0 ]; then DELTA="+$DELTA"; fi
LINE="- $(iso_now) context-spend step-$s_step: occupied=$OCCUPIED delta=$DELTA model=$MODEL ($PLAN)"
if AUDIT_FILE=$(audit_path "$BIONIC_ROOT"); then
  mkdir -p "$(dirname "$AUDIT_FILE")" 2>/dev/null && printf '%s\n' "$LINE" >> "$AUDIT_FILE" 2>/dev/null
fi
printf '%s\t%s\t%s\t%s\n' "$PLAN" "$BIONIC_SID" "$STEP" "$OCCUPIED" > "$STATE" 2>/dev/null || true
return "$_adv"
}

# ─── stop_landing_gate ───
#
# Stop sweeps: a row whose agent_id left background_tasks[] has landed, and each declaring a deliverable is judged once
# (`session-sweeper.sh verdict`), marked landing-swept/v1, and refused once when UNMET and not acked. A teammate never
# leaves background_tasks[], so SubagentStop judges it at its own stop and the sweep only rechecks it.
# [WALL: tests/landing-gate.test.sh]

stop_landing_gate() {  # <event> -> 0 nothing · 1 advisory · 2 block
  local _ev="${1:-}" _adv=0
  local EVENT MODE STOP_AGENT_ID STOP_AGENT_NAME LIVE_IDS ROSTER_FILE SWEEPER
  local CANDIDATES LINE REFUSALS REFUSE_KIND NOW AID NAME KIND CFILES
  local VERDICT VERDICT_RC STATE
  local LG_WT LG_MAIN_BRANCH LG_BASE LG_WHY LG_WORKING_BRANCH
  local LG_ROW_RC LG_ROW_ID LG_ROW_BASE LG_FALLBACK_WHY LG_BASE_SRC LG_RUN_PLAN
  local _LG_ROW_ID _LG_ROW_BASE
  local LG_OUTSIDE LG_DF LG_FIX LG_FIX_FILES

EVENT="$_ev"
case "$EVENT" in
  ""|Stop)      MODE=sweep ;;
  SubagentStop) MODE=landing ;;
  *)            return "$_adv" ;;
esac

STOP_AGENT_ID=""
STOP_AGENT_NAME=""
LIVE_IDS=""

if [ "$MODE" = "sweep" ]; then
  # The live set. A missing key is not an empty set: that payload cannot tell landed from live.
  [ "$(bionic_jq 'if has("background_tasks") then "yes" else empty end')" = "yes" ] || return "$_adv"
  LIVE_IDS=$(bionic_jq '[.background_tasks[]?.id // empty] | join("|")')
  LIVE_IDS="|${LIVE_IDS//$'\n'/}|"
else
  # The landing arm reads no live set: the stopping teammate is still in it.
  STOP_AGENT_ID=$(bionic_jq .agent_id)
  [ -n "$STOP_AGENT_ID" ] || return "$_adv"
  # Shape-checked: the id goes into a marker line, where a | or a newline would forge a field.
  case "$STOP_AGENT_ID" in *[!A-Za-z0-9_.@-]*) return "$_adv" ;; esac
  STOP_AGENT_NAME=$(bionic_jq .agent_type)
  case "$STOP_AGENT_NAME" in *[!A-Za-z0-9_-]*) STOP_AGENT_NAME="" ;; esac
fi
[ -d "$BIONIC_ROOT" ] || return "$_adv"

[ "$BIONIC_ENGAGED" = 1 ] || return "$_adv"

ROSTER_FILE="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
# A symlink at any level would send the marker append outside the repo.
[ -e "$ROSTER_FILE" ] || return "$_adv"
[ -L "$BIONIC_ROOT/.bionic" ] && return "$_adv"
[ -L "$BIONIC_ROOT/.bionic/tmp" ] && return "$_adv"
[ -L "$ROSTER_FILE" ] && return "$_adv"

# No run predicate: a contract is owed for every agent this session launched, plan or none.

# The sweeper beside this hook, never one found through PATH.
SWEEPER="${_STOP_HOOK_DIR_ABS}/session-sweeper.sh"
[ -f "$SWEEPER" ] || return "$_adv"

# One pass over the roster, folded as `latest_rows` folds it. It prints <agent_id> TAB <name> TAB <kind> [TAB <files>],
# kind `verdict` (a first answer) or `recheck` (a supersession).
CANDIDATES=$(awk -v pfx="roster-state/${ROSTER_VERSION}|" -v spfx="${SWEPT_SCHEMA}|" -v sid="$BIONIC_SID" \
                 -v mode="$MODE" -v pid="$STOP_AGENT_ID" -v atype="$STOP_AGENT_NAME" '
  index($0, spfx) == 1 {
    nf = split($0, f, "|"); a = ""; mn = ""; ms = ""
    for (i = 1; i <= nf; i++) {
      if (a  == "" && substr(f[i], 1,  9) == "agent_id=") a  = substr(f[i], 10)
      if (mn == "" && substr(f[i], 1,  5) == "name=")     mn = substr(f[i], 6)
      if (ms == "" && substr(f[i], 1,  6) == "state=")    ms = substr(f[i], 7)
    }
    if (a != "") swept[a] = 1
    # The latest marker per name, file order being time: its state and its id. No apostrophe anywhere in this program.
    if (mn != "") { mstate[mn] = ms; if (a != "") magent[mn] = a }
    next
  }
  index($0, pfx) != 1 { next }
  {
    name = ""; rsession = ""; aid = ""; deliv = ""; tid = ""; fls = ""
    nf = split($0, f, "|")
    for (i = 1; i <= nf; i++) {
      if (name == ""     && substr(f[i], 1, 5)  == "name=")        name     = substr(f[i], 6)
      if (rsession == "" && substr(f[i], 1, 8)  == "session=")     rsession = substr(f[i], 9)
      if (aid == ""      && substr(f[i], 1, 9)  == "agent_id=")    aid      = substr(f[i], 10)
      if (deliv == ""    && substr(f[i], 1, 12) == "deliverable=") deliv    = substr(f[i], 13)
      if (tid == ""      && substr(f[i], 1, 12) == "teammate_id=") tid      = substr(f[i], 13)
      if (fls == ""      && substr(f[i], 1, 6)  == "files=")       fls      = substr(f[i], 7)
    }
    if (rsession != "" && rsession != sid) next
    if (name == "") name = "(unnamed)"
    gsub(/\t/, " ", name)
    if (!(name in seen)) { seen[name] = 1; order[++n] = name }
    if (aid != "") agent[name] = aid
    if (tid != "") tm[name] = tid
    dl[name] = deliv
    gsub(/\t/, " ", fls)
    fl[name] = fls
  }
  END {
    if (mode == "landing") {
      nm = ""
      # By id first: the recorder fills the payload id onto the row at SubagentStart.
      for (i = 1; i <= n; i++) {
        k = order[i]
        if (tm[k] == "") continue
        if ((k in agent) && agent[k] != "" && agent[k] == pid) nm = k
      }
      # By name second, over teammate rows only.
      if (nm == "" && atype != "" && (atype in seen) && tm[atype] != "") nm = atype
      # A stop on no row of ours, as the harness sends for its own agents, is not ours to answer.
      if (nm == "") exit
      if (dl[nm] == "") exit                # declares nothing; MET vacuously either way
      a = ((nm in agent) && agent[nm] != "") ? agent[nm] : pid
      if (a == "") exit
      # Both keys: the marker may carry the row id or the payload id.
      if ((a in swept) || (pid in swept)) exit
      printf "%s\t%s\t%s\t%s\n", a, nm, "verdict", fl[nm]
      exit
    }

    for (i = 1; i <= n; i++) {
      nm = order[i]
      # Teammates are the SubagentStop arm; the sweep only supersedes a latest UNMET whose deliverable is now found.
      if (tm[nm] != "") {
        if (!(nm in mstate)) continue       # unanswered: not this arm to answer
        if (mstate[nm] != "UNMET") continue # the current answer is no failure; nothing to supersede
        if (dl[nm] == "") continue          # declares nothing; MET vacuously either way
        ra = ""
        # The id off the marker first: a teammate row carries no agent_id.
        if ((nm in magent) && magent[nm] != "") ra = magent[nm]
        else if ((nm in agent) && agent[nm] != "") ra = agent[nm]
        if (ra == "") continue
        printf "%s\t%s\t%s\n", ra, nm, "recheck"
        continue
      }
      if (!(nm in agent)) continue          # never confirmed: cannot be placed
      if (dl[nm] == "") continue            # declares nothing; MET vacuously either way
      if (agent[nm] in swept) continue      # already answered for, once and for all
      printf "%s\t%s\t%s\t%s\n", agent[nm], nm, "verdict", fl[nm]
    }
  }
' "$ROSTER_FILE" 2>/dev/null)

[ -n "$CANDIDATES" ] || return "$_adv"

LINE=""
_field() {  # <key> — by key, never by position, as every reader of these lines does
  printf '%s' "$LINE" | tr '|' '\n' | grep "^$1=" | head -1 | cut -d= -f2-
}

REFUSALS=""
# The first kind of refusal found names the one line; every row's paragraph rides the detail.
REFUSE_KIND=""

NOW=$(iso_now)

while IFS=$'\t' read -r AID NAME KIND CFILES; do
  [ -n "$AID" ] && [ -n "$NAME" ] || continue
  # Still in flight: no verdict and no marker, its one answer still owed.
  case "$LIVE_IDS" in *"|$AID|"*) continue ;; esac

  # From the repo, with the session key; a failed cd exits 9, out of the verb's exit-1 band.
  VERDICT=$( cd "$BIONIC_ROOT" 2>/dev/null || exit 9
             CLAUDE_CODE_SESSION_ID="$BIONIC_SID" bash "$SWEEPER" verdict "$NAME" 2>/dev/null )
  VERDICT_RC=$?

  # Any code but 0 or 1 is no answer, and marks nothing.
  case "$VERDICT_RC" in 0|1) : ;; *) continue ;; esac

  LINE=$(printf '%s\n' "$VERDICT" | grep -F 'landing-verdict/v1|' | head -1)
  [ -n "$LINE" ] || continue

  STATE=$(_field state)

  # A recheck marks only a changed answer, MET; another UNMET would repeat at every turn end.
  if [ "$KIND" = "recheck" ] && [ "$STATE" != "MET" ]; then
    continue
  fi

  # Marked per row, so a sweep killed mid-loop keeps every verdict it reached.
  swept_marker_write "$ROSTER_FILE" "$NOW" "$BIONIC_SID" "$NAME" "$AID" "$STATE"

  # A supersession never speaks: the row was refused once, and the gate blocks once.
  [ "$KIND" = "recheck" ] && continue

  if [ -n "$CFILES" ]; then
    LG_WT=$(_lg_worktree_for_name "$BIONIC_ROOT" "$NAME")
    if [ -n "$LG_WT" ] && [ -d "$LG_WT" ]; then
      # The diff base: the row's declared base, else a merge-base with the plan's working-branch:, else with the main
      # checkout's branch; a fallback says why.
      LG_ROW_ID=""; LG_ROW_BASE=""; LG_FALLBACK_WHY=""; LG_ROW_RC=0; LG_RUN_PLAN=""
      case "$BIONIC_RUN_WORD" in
        bound-open) LG_RUN_PLAN="$BIONIC_RUN_PLAN" ;;
        fallback)
          stop_unbound_advise "$BIONIC_RUN_PLAN" && _adv=1
          LG_FALLBACK_WHY="session unbound"
          ;;
      esac
      if [ -n "$LG_RUN_PLAN" ]; then
        _lg_row_for_tree "$LG_RUN_PLAN" "${LG_WT##*/}" || LG_ROW_RC=$?
        LG_ROW_ID="$_LG_ROW_ID"; LG_ROW_BASE="$_LG_ROW_BASE"
      fi
      LG_BASE=""
      if [ "$LG_ROW_RC" = 3 ]; then
        LG_FALLBACK_WHY="two rows of the plan name this tree"
      elif [ -n "$LG_ROW_BASE" ]; then
        LG_BASE=$(git -C "$LG_WT" merge-base "$LG_ROW_BASE" HEAD 2>/dev/null)
        # No apostrophe in this string: a bare quote would swallow the rest of the function and still parse.
        [ -n "$LG_BASE" ] || LG_FALLBACK_WHY="row ${LG_ROW_ID} declares base ${LG_ROW_BASE}, which is not a commit this tree holds"
      elif [ -n "$LG_ROW_ID" ]; then
        LG_FALLBACK_WHY="row ${LG_ROW_ID} declares no base"
      fi

      LG_WORKING_BRANCH=""
      [ -n "$LG_RUN_PLAN" ] && LG_WORKING_BRANCH=$(plan_working_branch "$LG_RUN_PLAN")
      LG_MAIN_BRANCH=""
      LG_BASE_SRC=""
      if [ -n "$LG_WORKING_BRANCH" ] \
        && git -C "$BIONIC_ROOT" show-ref --verify --quiet "refs/heads/${LG_WORKING_BRANCH}"; then
        LG_MAIN_BRANCH="$LG_WORKING_BRANCH"
        LG_BASE_SRC=working-branch
      else
        LG_MAIN_BRANCH=$(git -C "$BIONIC_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null)
        # A detached checkout prints HEAD, which resolves inside the tree to its own tip, and the diff would read empty.
        case "$LG_MAIN_BRANCH" in HEAD) LG_MAIN_BRANCH="" ;; esac
        [ -n "$LG_MAIN_BRANCH" ] && LG_BASE_SRC=checkout
      fi

      # A fallback is announced, except to the plan's working-branch for a tree no row names: the plan declared it.
      if [ -z "$LG_BASE" ] && [ -n "$LG_MAIN_BRANCH" ]; then
        if [ "$LG_BASE_SRC" = working-branch ]; then
          if [ -n "$LG_FALLBACK_WHY" ]; then
            fold_advise "landing gate: ${LG_FALLBACK_WHY}; diffing against working-branch ${LG_MAIN_BRANCH}"; _adv=1
          fi
        else
          fold_advise "landing gate: ${LG_FALLBACK_WHY:-no declared base} and no working-branch resolves; diffing against ${LG_MAIN_BRANCH}"; _adv=1
        fi
      fi

      if [ -z "$LG_BASE" ] && [ -n "$LG_MAIN_BRANCH" ]; then
        LG_BASE=$(git -C "$LG_WT" merge-base "$LG_MAIN_BRANCH" HEAD 2>/dev/null)
      fi
      if [ -z "$LG_BASE" ]; then
        # Announced inert: a wall that is off and quiet reads as a wall that passes everything.
        if [ -z "$LG_MAIN_BRANCH" ]; then
          LG_WHY="the main checkout is on no branch (detached HEAD), so there is no branch to take a merge-base from"
        else
          LG_WHY="no merge-base between ${LG_MAIN_BRANCH} and this tree"
        fi
        fold_advise "landing-gate: ${LG_WHY} — the Files: reconciliation is INERT for row ${NAME}; its diff was NOT checked against '${CFILES}'"; _adv=1
      fi
      if [ -n "$LG_BASE" ]; then
        LG_OUTSIDE=""
        # Each path is one quoted --files+ word, as the diff spells it: a path may hold a space.
        LG_FIX_FILES=""
        while IFS= read -r LG_DF; do
          [ -n "$LG_DF" ] || continue
          _lg_path_declared "$LG_DF" "$CFILES" && continue
          LG_OUTSIDE="${LG_OUTSIDE}${LG_OUTSIDE:+ }${LG_DF}"
          LG_FIX_FILES="${LG_FIX_FILES} --files+ $(refuse_quote "$LG_DF")"
        done <<LGDIFF
$(git -C "$LG_WT" diff --name-only "${LG_BASE}..HEAD" 2>/dev/null)
LGDIFF
        if [ -n "$LG_OUTSIDE" ]; then
          [ -n "$REFUSE_KIND" ] || REFUSE_KIND=undeclared
          LG_FIX="bash $(refuse_shell_word "$(refuse_plugin_root)/hooks/session-poker.sh") amend $(refuse_quote "$NAME")${LG_FIX_FILES} --reason $(refuse_quote "the landing diff touched files Files: did not declare")"
  REFUSALS="${REFUSALS}LANDING DIFF OUTSIDE Files: — ${NAME} touched: ${LG_OUTSIDE} — not declared. Declare them (main runs it), or revert them before landing:
    ${LG_FIX}
"
        fi
      fi
    fi
  fi

  [ "$VERDICT_RC" -eq 1 ] || continue
  [ "$STATE" = "UNMET" ] || continue

  [ "$(_field acked)" = "yes" ] && continue

  # The verb's detail, prefixed by the row: a sweep answers about contracts, not about whoever stops.
  [ -n "$REFUSE_KIND" ] || REFUSE_KIND=unmet
  REFUSALS="${REFUSALS}LANDING CONTRACT UNMET — ${NAME}: $(_field detail). Land the contract (write the named artifacts), or stop again to pass — this gate blocks once.
"
done <<EOF
$CANDIDATES
EOF

[ -n "$REFUSALS" ] || return "$_adv"
# On SubagentStop the refusal goes to the writer, on that event's one channel; on Stop it is the orchestrator's duty.
local LG_CHANNEL=exit2
[ "$_ev" = Stop ] && LG_CHANNEL=duty
case "$REFUSE_KIND" in
  undeclared) fold_block "$LG_CHANNEL" stop "this branch touched undeclared files" "declare them, or revert them" "$REFUSALS" ;;
  *)          fold_block "$LG_CHANNEL" stop "a dispatched agent's contract is unmet" "write the named artifacts" "$REFUSALS" ;;
esac
return 2
}

# stop_wait_cell <plan> -> `<cell> <row>`: the Tasks cell a person edits to make a row wait, and the word the edit adds
# for the open row it waits on. A version-15 page holds a task's waits in its deps cell, a row by its id and a ruling as
# `approval:DN`; an older page in its reads cell, a row by its record, the ruling the same.
stop_wait_cell() {
  bionic_need plan-read.sh plan_read_header
  case "$(plan_read_header "${1:-}" canonical_sdlc_version 2>/dev/null)" in
    canonical_sdlc_version=15) printf 'deps RID\n' ;;
    *) printf 'reads RECORD\n' ;;
  esac
}

# ─── stop_patrol_duties ───
#
# Stop only: the turn end is refused once when a ready row is left undispatched with room for it, or a stand-down the
# tick ordered since the previous turn end is unanswered. A row that should wait is made not ready by a fact of the
# plan; no reply answers one. Blocks one per turn are never consecutive, so the CLI's consecutive-block override never
# engages. It writes nothing.
# [WALL: tests/patrol-duties-gate.test.sh]

stop_patrol_duties() {  # <event> -> 0 nothing · 1 advisory · 2 block
  local _ev="${1:-}" _adv=0
  local TRANSCRIPT HOOK_DIR PLAN PLAN_NAME STREAM
  local FILL_MISSING FILL_REASON FILL_FORMS _fill_detail
  local FILL_SRC FILL_FACT FILL_FIX _FF_SHOWN _FF_MORE _FF_ID _fd_cell _fd_row _fd_what
  local -a _FF_IDS
  local STANDDOWN_MISSING STANDDOWN_REASON _SD_BOUND _SD_SET

  case "$_ev" in Stop) : ;; *) return 0 ;; esac

TRANSCRIPT=$(bionic_jq .transcript_path)
[ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ] && [ ! -L "$TRANSCRIPT" ] || return "$_adv"

HOOK_DIR="$_STOP_HOOK_DIR_ABS"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$_STOP_HOOK_DIR_RAW"
[ "$BIONIC_ENGAGED" = 1 ] || return "$_adv"

PLAN="$BIONIC_RUN_PLAN"
case "$BIONIC_RUN_WORD" in
  bound-open) : ;;
  fallback)
    stop_unbound_advise "$PLAN" && _adv=1
    PLAN=""
    ;;
  bound-closed)
    fold_advise "patrol-duties-gate: bound plan closed — $PLAN; this session has no open run"; _adv=1
    PLAN=""
    ;;
  bound-unreadable)
    # Held once: every wall measuring against this plan is blind.
    fold_advise "patrol-duties-gate: bound plan unreadable — $PLAN"
    fold_block block stop "the bound plan cannot be read" "restore read access to the plan" \
      "The plan this session is bound to exists and cannot be read: $PLAN
It is not closed and it is not gone, so no other plan is read in its place. Until it can be
read, commits against it are refused and the tick cannot fill from it.
Fix: restore read access (chmod u+r on the plan, u+rx on its folder)."
    return 2
    ;;
  none|*)
    PLAN=""
    ;;
esac
PLAN_NAME=""
[ -n "$PLAN" ] && [ -f "$PLAN" ] && PLAN_NAME="${PLAN##*/}"

# The turn's facts, computed once per Stop (`stop_turn_facts`).
stop_turn_facts || return "$_adv"
STREAM="$_ST_STREAM"
[ -n "$STREAM" ] || return "$_adv"

# The fill duty: the ready set is the plan's, the occupancy the roster's, the width the gate's; the one transcript fact
# is the turn's launches, so no printed line answers a row.
FILL_SRC=""
FILL_MISSING=""
if [ "${_ST_GAP:-0}" -gt 0 ] 2>/dev/null && [ "$_ST_STATE" = ok ]; then
  FILL_SRC="GAP"
  FILL_MISSING="$_ST_NAMED"
fi

if [ "$FILL_SRC" = "GAP" ]; then
  # One line naming every ready row; the model's copy adds the dispatch line and the three forms that make a row wait.
  # ID, RECORD, RID, N and WORDS are placeholders a shell does not read as a redirect.
  _fd_poker="$(refuse_shell_word "${HOOK_DIR}/session-poker.sh")"
  read -r _fd_cell _fd_row <<< "$(stop_wait_cell "$PLAN")"
  _fd_what="the record of the open row it waits on; an empty cell is its kind's default, written out first"
  [ "$_fd_row" = RECORD ] || _fd_what="the id of the open row it waits on"
  FILL_FORMS="dispatch ${FILL_MISSING// /,}, or make each wait by one of three forms:"
  FILL_FORMS="${FILL_FORMS}"$'\n'"a dependency: edit ID's ${_fd_cell} cell in the plan to add ${_fd_row} (${_fd_row}: ${_fd_what}), ${PLAN_EDIT_HOW}"
  FILL_FORMS="${FILL_FORMS}"$'\n'"a read of a ruling: edit ID's ${_fd_cell} cell in the plan to add approval:DN (DN: the decision nobody has ruled), ${PLAN_EDIT_HOW}"
  FILL_FORMS="${FILL_FORMS}"$'\n'"an order: bash ${_fd_poker} order 'WORDS' (WORDS: what the user said)"
  FILL_REASON="ready with room: ${FILL_MISSING}; dispatch them, or make each wait: a dependency (add ${_fd_row} to ID's ${_fd_cell} cell in the plan), a read of a ruling (add approval:DN to it) or an order (bash ${_fd_poker} order 'WORDS')"
  # refuse.sh writes `bionic: stop refused — <fact> (<fix>)` in 100 columns, so the fact keeps to 44: ids that do not
  # fit read "+N more", and the dispatch line names them all.
  FILL_FIX="dispatch, or make each wait"
  FILL_FACT="ready with room:"
  _FF_SHOWN=""; _FF_MORE=0
  read -r -a _FF_IDS <<< "$FILL_MISSING"
  if [ $(( ${#FILL_FACT} + 1 + ${#FILL_MISSING} )) -le 44 ]; then
    _FF_SHOWN=" ${FILL_MISSING}"
  else
    for _FF_ID in ${_FF_IDS[@]+"${_FF_IDS[@]}"}; do
      if [ "$_FF_MORE" -eq 0 ] && [ $(( ${#FILL_FACT} + ${#_FF_SHOWN} + 1 + ${#_FF_ID} )) -le 34 ]; then
        _FF_SHOWN="${_FF_SHOWN} ${_FF_ID}"
      else
        _FF_MORE=$((_FF_MORE + 1))
      fi
    done
  fi
  FILL_FACT="${FILL_FACT}${_FF_SHOWN}"
  [ "$_FF_MORE" -gt 0 ] && FILL_FACT="${FILL_FACT} +${_FF_MORE} more"
else
  FILL_REASON=""
fi

# The stand-down duty: the set is what the tick wrote to disk since the previous turn end (`stop_standdown_set`). A
# name is answered by an unrefused main-thread TaskStop of it, an ack, a hold, or `standdown-declined: <name> <reason>`
# in the reply's own text.
STANDDOWN_MISSING=""
_SD_BOUND="$_ST_PREV_END"
_SD_SET="$(stop_standdown_set "$_SD_BOUND")"
if [ -n "$_SD_SET" ]; then
  STANDDOWN_MISSING=$(printf '%s\n' "$STREAM" | awk -F'\t' -v want="$_SD_SET" '
    $1 == "USER" { n = 0; answered = " "; next }
    $1 == "SD-DECLINE" { answered = answered $2 " "; next }
    $1 == "STOP"       { n++; sw[n] = $2; sid[n] = $3; next }
    $1 == "AGENTERR"   { if ($2 != "") err[$2] = 1; next }
    END {
      for (i = 1; i <= n; i++) {
        if (sid[i] != "" && (sid[i] in err)) continue
        answered = answered sw[i] " "
      }
      m = split(want, names, /[ \t\n]+/)
      missing = ""
      for (i = 1; i <= m; i++) {
        id = names[i]
        if (id == "" || id !~ /^[A-Za-z0-9_.-]+$/) continue
        pat = id
        gsub(/\./, "[.]", pat)
        if (answered ~ ("(^|[^A-Za-z0-9_.-])" pat "([^A-Za-z0-9_.-]|$)")) continue
        if (index(" " missing " ", " " id " ") > 0) continue
        missing = missing (missing == "" ? "" : " ") id
      }
      if (missing != "") print missing
    }
  ')
fi

# A decline is written as `session-poker.sh hold` writes a hold, so the tick leaves the agent while it is unchanged.
if [ -n "$_SD_SET" ] && [ -f "${HOOK_DIR}/session-poker.sh" ]; then
  printf '%s\n' "$STREAM" | awk -F'\t' '
    $1 == "USER" { n = 0; split("", why); next }
    $1 == "SD-DECLINE" { if (!($2 in why)) order[++n] = $2; why[$2] = $3; next }
    END { for (i = 1; i <= n; i++) printf "%s\t%s\n", order[i], why[order[i]] }
  ' | while IFS=$'\t' read -r _sd_name _sd_why; do
    case " $_SD_SET " in *" $_sd_name "*) : ;; *) continue ;; esac
    ( cd "$BIONIC_ROOT" 2>/dev/null || exit 9
      CLAUDE_CODE_SESSION_ID="$BIONIC_SID" bash "${HOOK_DIR}/session-poker.sh" hold "$_sd_name" "$_sd_why" ) >/dev/null 2>&1
  done
fi

if [ -n "$STANDDOWN_MISSING" ]; then
  # One hold command per name, each pasteable: the poker path one shell word, the reason a quoted placeholder.
  STANDDOWN_HOLDS=""
  _sd_poker="$(refuse_shell_word "${HOOK_DIR}/session-poker.sh")"
  for _sd_hold in $STANDDOWN_MISSING; do
    STANDDOWN_HOLDS="${STANDDOWN_HOLDS}${STANDDOWN_HOLDS:+; }bash ${_sd_poker} hold ${_sd_hold} 'why it stays up'"
  done
  STANDDOWN_REASON="Patrol stand-down unanswered: the tick stood down ${STANDDOWN_MISSING} (contract MET, the agent still on the panel, the stop order written) and this turn neither stopped, held nor declined them. TaskStop each. To keep an idle agent up, run: ${STANDDOWN_HOLDS} — the tick then stops ordering it while nothing about it changes. Then stop again — this gate blocks once."
else
  STANDDOWN_REASON=""
fi

# The duties are told together: the next stop passes, so a duty left out of the first refusal is never named.
TELL_REASON="$FILL_REASON"
[ -n "$STANDDOWN_REASON" ] && TELL_REASON="${TELL_REASON}${TELL_REASON:+ }${STANDDOWN_REASON}"
if [ -n "$TELL_REASON" ]; then
    # refuse.sh caps the line at 100 columns and the fix at six words.
  if [ -n "$FILL_REASON" ] && [ -n "$STANDDOWN_REASON" ]; then
    fold_block duty stop "a FILL and a STANDDOWN went unanswered" \
      "dispatch, make wait, stop, or hold" "$TELL_REASON"
  elif [ -n "$FILL_REASON" ]; then
    _fill_detail="$FILL_FORMS"
    fold_block duty stop "$FILL_FACT" "$FILL_FIX" "$_fill_detail"
  else
    fold_block duty stop "a STANDDOWN went unanswered" "stop each agent, or decline" \
      "$TELL_REASON"
  fi
  return 2
fi
return "$_adv"
}

# ─── stop_turn_facts and stop_fill_ledger ───
#
# One computation of a turn's facts, shared by the fill duty and the stop event, so the two cannot disagree; once per
# process. `stop_turn_facts` returns 0 when the turn could be read, else 1, and sets:
#   _ST_STREAM      the records below; _ST_PLAN the bound open plan or empty; _ST_LIVE 1 past Step 3
#   _ST_PREV_END    the last turn end before this turn's prompt, else the epoch's start
#   _ST_TURN _ST_MARK_TS   the prompt's uuid (else its timestamp) and its timestamp
#   _ST_LAUNCHED    this turn's main-thread Agent names not refused, a row's id where its roster row has row=
#   _ST_CURRENT _ST_STATE _ST_CEILING _ST_WIDTH _ST_OPEN _ST_FREE   the ledger's numbers
#   _ST_READY _ST_READY_N _ST_SENT   every ready id, untrimmed; their count; how many this turn launched
#   _ST_MISSED      min(free, ready writers not launched) + the ready read-only rows not launched
#   _ST_GAP _ST_NAMED   the ready rows not launched, writers only while a slot is free, and their ids
# The records, reset at every prompt, tab-separated, values squashed of tabs and newlines:
#   USER <text> <ts> <uuid>   a user text record, less the fed-back Stop refusal (isMeta or isSynthetic, "Stop hook
#                             feedback:") and a turnCompanion record; isMeta alone is a scheduled prompt, a turn
#   TOOL <name> <path/cmd> <fields> · AGENT <name> <id> · STOP <task words> <id>   main-thread tool_uses
#   AGENTERR <id>             an is_error tool_result: a refused dispatch or TaskStop
#   END <ts>                  a turn end (stop_hook_summary)
#   SD-DECLINE <name> <reason>   `standdown-declined: <name> <reason>` starting a line of main-thread assistant text
# The window holds about 7.5 times the largest turn measured.
SCAN_WINDOW_LINES=2000
stop_turn_facts() {  # -> 0 facts computed · 1 nothing to read
  [ "${_ST_DONE:-0}" = 1 ] && return "${_ST_RC:-1}"
  _ST_DONE=1; _ST_RC=1
  _ST_STREAM=""; _ST_PLAN=""; _ST_LIVE=0; _ST_PREV_END=""; _ST_TURN=""; _ST_MARK_TS=""
  _ST_LAUNCHED=""; _ST_CURRENT=""; _ST_STATE=""; _ST_CEILING=""
  _ST_WIDTH=""; _ST_OPEN=""; _ST_FREE=""; _ST_READY=""; _ST_MISSED=""; _ST_NAMED=""
  _ST_READY_N=0; _ST_SENT=0
  _ST_GAP=""; _ST_LIVE_HEAD=""; _ST_FACTS=""
  local tr fold rest ready count want cap owed FILL_ROSTER FILL_ACKS FILL_OPEN
  local digest at rvat gap rcount rgap slot

  [ "$(bionic_jq .hook_event_name)" = Stop ] || return 1
  [ "${BIONIC_ENGAGED:-0}" = 1 ] || return 1
  tr="$(bionic_jq .transcript_path)"
  [ -n "$tr" ] && [ -f "$tr" ] && [ ! -L "$tr" ] || return 1

  case "$BIONIC_RUN_WORD" in
    bound-open) _ST_PLAN="$BIONIC_RUN_PLAN" ;;
  esac
  [ -n "$_ST_PLAN" ] && [ -f "$_ST_PLAN" ] || _ST_PLAN=""
  stop_facts_load

  _ST_STREAM=$(tail -n "$SCAN_WINDOW_LINES" "$tr" 2>/dev/null | jq -Rr '
    . as $line
    | (($line | fromjson?) // null) as $r
    | ($r != null
       and (($r.isSidechain // false) != true)
       and ((((($r.agentId // $r.agent_id) // "") | tostring)) == "")) as $main
    | (
        if ($main | not) then ""
        elif $r.type == "user" then
          ( if ($r.message.content | type) == "string" then $r.message.content
            else ([$r.message.content[]? | select(.type == "text") | .text] | join(" "))
            end )
        else $line
        end
      ) as $auth
    | ($main and $r.type == "user"
       and ( (($r.turnCompanion // false) == true)
             or ( ((($r.isMeta // false) == true) or (($r.isSynthetic // false) == true))
                  and (($auth // "") | startswith("Stop hook feedback:")) ) )) as $cont
    | (if ($r != null and $r.type == "system" and $r.subtype == "stop_hook_summary")
       then "END\t" + ((($r.timestamp // "") | tostring) | gsub("[\n\t\r]"; " ")) else empty end),
      ( if ($main and $r.type == "user" and (($r.message.content // []) | type) == "array") then
          $r.message.content[]?
          | select(.type == "tool_result" and (.is_error // false) == true)
          | "AGENTERR\t" + ((.tool_use_id // "") | tostring)
        else empty end ),
      ( if ($main and $r.type == "assistant" and (($r.message.content // []) | type) == "array") then
          ([$r.message.content[]? | select(.type == "text") | .text] | join("\n"))
          | [scan("(?:^|\n)standdown-declined:[ \t]*([A-Za-z0-9_.-]+)[^A-Za-z0-9_.\n-]([^\n]*[[:alnum:]])")] | .[]
          | "SD-DECLINE\t" + .[0] + "\t" + (.[1] | gsub("[\t\r]"; " "))
        else empty end ),
      (
        if ($main | not) then empty
        elif $r.type == "user" then
          ( if ($r.message.content | type) == "string" then $r.message.content
            else ([$r.message.content[]? | select(.type == "text") | .text] | join(" "))
            end ) as $t
          | select(($t // "") != "" and ($cont | not))
          | "USER\t" + ($t | gsub("[\n\t\r]"; " "))
            + "\t" + ((($r.timestamp // "") | tostring) | gsub("[\n\t\r]"; " "))
            + "\t" + ((($r.uuid // "") | tostring) | gsub("[\n\t\r]"; " "))
        elif $r.type == "assistant" then
          $r.message.content[]?
          | select(.type == "tool_use")
          | ( "TOOL\t" + (.name // "")
              + "\t" + (((.input.file_path // .input.path // .input.command // "") | tostring) | gsub("[\n\t\r]"; " "))
              + "\t" + (([.input.name?, .input.description?, .input.subagent_type?, .input.prompt?,
                          .input.task_id?]
                         | map(select(. != null) | tostring) | join(" ")) | gsub("[\n\t\r]"; " ")) ),
            ( if .name == "Agent" then
                "AGENT\t" + (((.input.name // .input.subagent_type // "agent") | tostring) | gsub("[\n\t\r|, ]"; "_"))
                + "\t" + ((.id // "") | tostring)
              else empty end ),
            ( if .name == "TaskStop" then
                "STOP\t" + (([.input.task_id?, .input.name?, .input.shell_id?]
                              | map(select(. != null) | tostring) | join(" ")) | gsub("[\n\t\r]"; " "))
                + "\t" + ((.id // "") | tostring)
              else empty end )
        else empty
        end
      )
  ' 2>/dev/null) || _ST_STREAM=""
  [ -n "$_ST_STREAM" ] || return 1
  _ST_RC=0

  # THE TURN, FOLDED ONCE. One output line, its fields joined by the unit separator (0x1f):
  # a tab is whitespace to `read`, so two empty fields in a row would collapse into one.
  fold="$(printf '%s\n' "$_ST_STREAM" | awk -F'\t' '
    $1 == "END"  { if ($2 != "") lastend = $2; next }
    $1 == "USER" {
      prev = lastend
      ts = $3; key = ($4 != "" ? $4 : $3)
      n = 0
      next
    }
    $1 == "AGENT"    { n++; an[n] = $2; aid[n] = $3; next }
    $1 == "AGENTERR" { if ($2 != "") err[$2] = 1; next }
    END {
      launched = ""
      for (i = 1; i <= n; i++) {
        if (aid[i] != "" && (aid[i] in err)) continue
        launched = launched (launched == "" ? "" : ",") an[i]
      }
      printf "%s\037%s\037%s\037%s\n", (prev == "" ? "0000-00-00T00:00:00Z" : prev), key, ts, launched
    }')"
  IFS=$'\037' read -r _ST_PREV_END _ST_TURN _ST_MARK_TS _ST_LAUNCHED <<< "$fold"
  [ -n "$_ST_PREV_END" ] || _ST_PREV_END="0000-00-00T00:00:00Z"

  # The tick's digest (lib/patrol.sh). One older than the previous turn end, or with no at=, is no digest.
  digest="$(tick_digest_path "$BIONIC_ROOT" "$BIONIC_SID")"
  at="$(tick_digest_field "$digest" at)"
  {
    # A fresh digest's head and facts_state go to the ready set (the wall reads no git and runs no judge), unless a
    # review proof is as new or newer: that review then waits a tick.
    if [ -n "$at" ] && ! [ "${at:0:19}" \< "${_ST_PREV_END:0:19}" ]; then
      _ST_LIVE_HEAD="$(tick_digest_field "$digest" head)"
      _ST_FACTS="$(tick_digest_field "$digest" facts_state)"
      if { [ -n "$_ST_LIVE_HEAD" ] || [ -n "$_ST_FACTS" ]; } && [ -n "$_ST_PLAN" ]; then
        if ! rvat="$(fill_review_at "$_ST_PLAN")"; then _ST_LIVE_HEAD=""; _ST_FACTS=""
        elif [ -n "$rvat" ] && ! [ "${rvat:0:19}" \< "${at:0:19}" ]; then _ST_LIVE_HEAD=""; _ST_FACTS=""; fi
      fi
    fi
  }

  [ -n "$_ST_PLAN" ] && fill_ledger_live "$_ST_PLAN" || return 0
  _ST_LIVE=1
  _ST_CURRENT="$(_fill_current_field "$_ST_PLAN")"
  # A person's cap or none: a probe's number caps nothing.
  _ST_CEILING="$(fill_cap "$_ST_PLAN")"

  # hold when the gate gives no room for a ready writer row; a gate that will not answer is ok with no room.
  _ST_STATE=ok

  # The open set; a symlinked roster or ledger leaves the numbers unknown, since zero would refuse more.
  FILL_ROSTER="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
  FILL_ACKS="$BIONIC_ROOT/.bionic/tmp/sweeper-${BIONIC_SID}.state"
  if [ -L "$FILL_ROSTER" ] || [ -L "$FILL_ACKS" ]; then
    return 0
  fi
  # A launch whose roster row carries row= counts as that row; one without is matched by name.
  if declare -F fill_launched_rows >/dev/null 2>&1; then
    _ST_LAUNCHED="$(fill_launched_rows "$FILL_ROSTER" "$BIONIC_SID" "$_ST_LAUNCHED")"
  fi
  # The writers only: a read-only role takes no slot, as the dispatch wall and the tick count it.
  FILL_OPEN="$(roster_open_names "$FILL_ROSTER" "$FILL_ACKS" "$BIONIC_SID" | budget_open_writers "$FILL_ROSTER")"
  case "$FILL_OPEN" in ''|*[!0-9]*) FILL_OPEN=0 ;; esac
  _ST_OPEN="$FILL_OPEN"

  # Every ready row, untrimmed, read-only ones included; the trim to the free slots is below.
  ready="$(UNITS_LIVE_HEAD="$_ST_LIVE_HEAD" UNITS_FACTS_STATE="$_ST_FACTS" fill_ready_tagged "$_ST_PLAN" 2>/dev/null)"

  # The width, asked as the tick asks it, so both name the same rows. Counted in this shell, never in $( ): bash 3.2
  # reads a case pattern's ) there as the end.
  want=0
  while IFS=$'\t' read -r rest slot; do
    [ "$slot" = w ] || continue
    fill_row_launched "$rest" "$_ST_LAUNCHED" && continue
    want=$((want + 1))
  done <<ST_WANT
$ready
ST_WANT
  cap="$_ST_CEILING"
  owed="$(roster_open_names "$FILL_ROSTER" "$FILL_ACKS" "$BIONIC_SID" | fill_gate_owed "$FILL_ROSTER" "$BIONIC_SID")"
  _ST_WIDTH="$(fill_gate_width "$_ST_OPEN" "$owed" "$want" "$cap")"
  case "$_ST_WIDTH" in ''|*[!0-9]*) _ST_WIDTH="$_ST_OPEN" ;; esac
  _ST_FREE=$(( _ST_WIDTH - _ST_OPEN ))
  [ "$_ST_FREE" -ge 0 ] || _ST_FREE=0
  if [ "$want" -gt 0 ] && [ "$_ST_FREE" -eq 0 ] && { [ -z "$cap" ] || [ "$_ST_OPEN" -lt "$cap" ]; }; then
    _ST_STATE=hold
  fi
  count=0; gap=0; rcount=0; rgap=0; _ST_READY=""; _ST_NAMED=""
  while IFS=$'\t' read -r rest slot; do
    [ -n "$rest" ] || continue
    _ST_READY_N=$((_ST_READY_N + 1))
    _ST_READY="${_ST_READY}${_ST_READY:+ }${rest}"
    if fill_row_launched "$rest" "$_ST_LAUNCHED"; then
      _ST_SENT=$((_ST_SENT + 1))
      continue
    fi
    if [ "$slot" = r ]; then
      rcount=$((rcount + 1))
      rgap=$((rgap + 1))
      _ST_NAMED="${_ST_NAMED}${_ST_NAMED:+ }${rest}"
      continue
    fi
    count=$((count + 1))
    gap=$((gap + 1))
    [ "$_ST_FREE" -gt 0 ] && _ST_NAMED="${_ST_NAMED}${_ST_NAMED:+ }${rest}"
  done <<ST_READY
$ready
ST_READY
  _ST_MISSED=$(( (count < _ST_FREE ? count : _ST_FREE) + rcount ))
  _ST_GAP=$(( (_ST_FREE > 0 ? gap : 0) + rgap ))
  return 0
}

# On Stop, the person's ledger items not yet sent are sent once (lib/owed.sh), its step items closed first once the plan
# is approved. Before the re-entry guard, so the turn's last Stop sends too. Silent, never a verdict.
stop_owed_send() {  # <event> -> always 0
  [ "${1:-}" = Stop ] || return 0
  declare -F owed_send >/dev/null 2>&1 || return 0
  local k open
  stop_facts_load
  if [ "${BIONIC_RUN_WORD:-}" = bound-open ] && [ -n "${BIONIC_RUN_PLAN:-}" ] \
     && fill_plan_approved "$BIONIC_RUN_PLAN" >/dev/null 2>&1; then
    # The open items are listed once and only an open step item is closed: a close reads the store whole.
    open=$'\n'"$(owed_list 2>/dev/null)"
    for k in approve:step0 approve:step1 approve:step2 approve:step3; do
      case "$open" in *$'\n'"$k"$'\t'*) owed_close "$k" "plan approved-by" >/dev/null 2>&1 ;; esac
    done
  fi
  owed_send >/dev/null 2>&1
  return 0
}

# One stop event per Stop of an engaged run with a live ledger (lib/line.sh `line_event`), silent on every failure:
#   run/v1|ev=stop|session|turn|current|state|ceiling|width|open|free|ready|launched|declined|missed|idle|room|at
# idle: ready rows not launched while a slot was free; room: the free slots; declined: kept, empty. It runs before the
# re-entry guard, so a refused turn records twice under one turn= and the idle fold counts the later.
stop_fill_ledger() {  # <event> -> always 0
  stop_owed_send "${1:-}"
  [ "${1:-}" = Stop ] || return 0
  stop_turn_facts || return 0
  [ "$_ST_LIVE" = 1 ] || return 0
  local ready launched idle turn current
  bionic_need line.sh line_event || return 0
  ready="${_ST_READY// /,}"
  launched="$_ST_LAUNCHED"
  idle=""
  if [ "${_ST_FREE:-0}" -gt 0 ] 2>/dev/null; then
    local -a idle_ids
    local id
    read -r -a idle_ids <<< "$_ST_READY"
    for id in ${idle_ids[@]+"${idle_ids[@]}"}; do
      fill_row_launched "$id" "$_ST_LAUNCHED" && continue
      idle="${idle}${idle:+,}${id}"
    done
  fi
  # Every value is a number this function computed or is squashed here of a bar and a line break.
  turn="${_ST_TURN//[|$'\r\n']/ }"; current="${_ST_CURRENT//[|$'\r\n']/ }"
  launched="${launched//[|$'\r\n']/_}"; idle="${idle//[|$'\r\n']/_}"; ready="${ready//[|$'\r\n']/_}"
  line_event "$_ST_PLAN" stop "session=${BIONIC_SID//[|$'\r\n']/ }" "turn=${turn}" "current=${current}" "state=${_ST_STATE}" "ceiling=${_ST_CEILING}" "width=${_ST_WIDTH}" "open=${_ST_OPEN}" "free=${_ST_FREE}" "ready=${ready}" "launched=${launched}" "declined=" "missed=${_ST_MISSED}" "idle=${idle}" "room=${_ST_FREE}" >/dev/null 2>&1
  return 0
}

# The stand-down set: this session's by=patrol stop orders since <lower bound>, less a name held since, whose row the
# sweeper still reads MET and not acked, as the tick reads it. Silent on every unreadable fact.
stop_standdown_set() {  # <lower bound ISO, or empty> -> the names, space-joined
  local lb="${1:-}" orders targets vout roster held t
  [ -n "$lb" ] || return 0
  orders="$BIONIC_ROOT/.bionic/tmp/stop-orders-${BIONIC_SID}.state"
  [ -f "$orders" ] && [ ! -L "$orders" ] && [ -r "$orders" ] || return 0
  bionic_need fields.sh line_field_v || return 0
  targets="$(awk -v lb="${lb:0:19}" -v sid="$BIONIC_SID" "$_LINE_FIELDS_AWK"'
    index($0, "stop-order/v1|") == 1 {
      if (line_kv_of($0, "by") != "patrol") next
      s = line_kv_of($0, "session"); if (s != "" && s != sid) next
      at = substr(line_kv_of($0, "at"), 1, 19); if (at == "" || at < lb) next
      t = line_kv_of($0, "target"); if (t !~ /^[A-Za-z0-9_.-]+$/) next
      if (!(t in last) || at > last[t]) last[t] = at
    }
    END { for (t in last) printf "%s %s\n", t, last[t] }' "$orders" 2>/dev/null)"
  [ -n "$targets" ] || return 0
  # A hold written after a name's last order answers it; a newer order means the agent changed since.
  roster="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
  held=""
  if [ -f "$roster" ] && [ ! -L "$roster" ] && [ -r "$roster" ]; then
    held="$(awk "$_LINE_FIELDS_AWK"'
      index($0, "roster-state/") == 1 { nm = line_kv_of($0, "name"); if (nm != "") h[nm] = line_kv_of($0, "held") }
      END { for (nm in h) { at = substr(h[nm], 1, 19); if (at != "") printf "%s %s\n", nm, at } }' "$roster" 2>/dev/null)"
  fi
  targets="$(printf '%s\n' "$targets" | awk -v held="$held" '
    BEGIN { n = split(held, l, "\n"); for (i = 1; i <= n; i++) { split(l[i], p, " "); if (p[1] != "") h[p[1]] = p[2] } }
    NF == 2 && !(($1 in h) && h[$1] >= $2) { printf "%s ", $1 }')"
  [ -n "$targets" ] || return 0
  [ -f "${_STOP_HOOK_DIR_ABS}/session-sweeper.sh" ] || return 0
  # From the root with the session key; a failed cd exits 9, out of the verb's exit-1 band.
  vout=$( cd "$BIONIC_ROOT" 2>/dev/null || exit 9
          CLAUDE_CODE_SESSION_ID="$BIONIC_SID" bash "${_STOP_HOOK_DIR_ABS}/session-sweeper.sh" verdict 2>/dev/null )
  case "$?" in 0|1) : ;; *) return 0 ;; esac
  printf '%s\n' "$vout" | awk -v want=" $targets" "$_LINE_FIELDS_AWK"'
    index($0, "landing-verdict/v1|") == 1 {
      nm = line_kv_of($0, "name")
      if (line_kv_of($0, "state") != "MET" || line_kv_of($0, "acked") != "no") next
      if (index(want, " " nm " ") == 0 || (nm in seen)) next
      seen[nm] = 1; out = out (out == "" ? "" : " ") nm
    }
    END { if (out != "") print out }'
}

# ─── stop_patrol_revive ───
#
# Stop only, on a bound open run whose scale has a Patrol: a watcher that died without a word is said once. It never
# blocks: the turn-end hook starts the next watcher.
# [WALL: tests/patrol-revive.test.sh]

stop_patrol_revive() {  # <event> -> 0 nothing · 1 advisory · 2 block
  local _ev="${1:-}" _adv=0
  local HOOK_DIR _RUN_PLAN _lost

  case "$_ev" in Stop) : ;; *) return 0 ;; esac

HOOK_DIR="$_STOP_HOOK_DIR_ABS"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$_STOP_HOOK_DIR_RAW"
[ -d "$BIONIC_ROOT" ] || return "$_adv"

[ "$BIONIC_ENGAGED" = 1 ] || return "$_adv"

_RUN_PLAN="$BIONIC_RUN_PLAN"
case "$BIONIC_RUN_WORD" in
  bound-open) : ;;
  fallback)
    stop_unbound_advise "$_RUN_PLAN" && _adv=1
    return "$_adv"
    ;;
  bound-closed)
    fold_advise "patrol-revive: bound plan closed — $_RUN_PLAN; this session has no open run"; _adv=1
    return "$_adv"
    ;;
  bound-unreadable)
    fold_advise "patrol-revive: bound plan unreadable — $_RUN_PLAN"; _adv=1
    return "$_adv"
    ;;
  none|*)
    return "$_adv"
    ;;
esac

# A scale with no Patrol (lib/scale.sh `scale_patrol`) has none to be dead; an unreadable scale assumes one.
bionic_need scale.sh scale_patrol || :
if declare -F scale_patrol >/dev/null 2>&1 && [ "$(scale_patrol "$_RUN_PLAN")" = no ]; then
  return "$_adv"
fi

# One line, once, no block: hooks/watch.sh starts a new watcher at this turn end. The dead watcher is read from the
# record whichever hook ran first, and said= keeps a later turn end quiet.
bionic_need patrol.sh watch_lost || :
if declare -F watch_lost >/dev/null 2>&1 && _lost="$(watch_lost "$BIONIC_ROOT" "$BIONIC_SID")"; then
  fold_advise "bionic watch: stopped — the watcher (pid ${_lost}) died without a word; this turn's end starts another"
  _adv=1
  watch_lost_said "$BIONIC_ROOT" "$BIONIC_SID" "$_lost" >/dev/null 2>&1 || :
fi

return "$_adv"
}

# ─── the stop line: a turn end that leaves the run waiting only on the person says so, once ───
#
# On `fold_say`'s quiet channel, within 66 columns after the `Stop says: ` prefix. The watcher starts with this hook, so
# the hook waits, inside its timeout, for that watcher's first pass. Once per digest key; it runs last in the fold, so
# a refused turn marks nothing.
STOP_WATCH_LINE="bionic watch: waiting on you - it sends again until you reply"
STOP_WATCH_WAIT_DEFAULT=6
STOP_WATCH_CLAIM_GRACE=3
STOP_WATCH_SLACK=5

stop_said_path() {  # <root> <sid> -> the session's record of the last stop line said, or nothing
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  case "$2" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/stop-said-%s.state' "$1" "$2"
}

stop_watch_line() {  # <event> -> 0 nothing · 1 the line staged
  [ "${1:-}" = Stop ] || return 0
  [ "${BIONIC_ENGAGED:-0}" = 1 ] || return 0
  [ "${BIONIC_FOLD_BLOCKS:-0}" -eq 0 ] || return 0
  declare -F watch_record_path >/dev/null 2>&1 || return 0
  local rec prompt bound grace fresh live said key tmp
  rec="$(watch_record_path "$BIONIC_ROOT" "$BIONIC_SID")" || return 0
  _watch_read "$rec" || return 0
  stop_turn_facts >/dev/null 2>&1
  prompt="${_ST_MARK_TS%%.*}"; prompt="${prompt%Z}"
  [ -n "$prompt" ] || return 0
  prompt="${prompt}Z"
  bound="${BIONIC_STOP_WATCH_WAIT:-$STOP_WATCH_WAIT_DEFAULT}"
  case "$bound" in ''|*[!0-9]*) bound="$STOP_WATCH_WAIT_DEFAULT" ;; esac
  grace="$STOP_WATCH_CLAIM_GRACE"; [ "$grace" -le "$bound" ] || grace="$bound"
  fresh="$(date -u -v-"$((SECONDS + STOP_WATCH_SLACK))"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null     || date -u -d "-$((SECONDS + STOP_WATCH_SLACK)) seconds" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null)"
  while :; do
    case "$_WR_STATE" in
      resting)
        [[ "$_WR_AT" < "$prompt" ]] || break
        [ "$SECONDS" -lt "$grace" ] || break ;;
      watching)
        [ "$_WR_WAIT" != person ] || break
        live=no
        case "$_WR_PID" in ''|*[!0-9]*) : ;; *) kill -0 "$_WR_PID" 2>/dev/null && live=yes ;; esac
        if [ "$live" = yes ] && [ -n "$fresh" ] && ! [[ "$_WR_AT" < "$fresh" ]]; then
          [ "$SECONDS" -lt "$bound" ] || break
        else
          [ "$live" = no ] && [ "$SECONDS" -lt "$grace" ] || break
        fi ;;
      *) [ "$SECONDS" -lt "$grace" ] || break ;;
    esac
    sleep 0.2
    _watch_read "$rec" || return 0
  done
  [ "$_WR_STATE" = watching ] && [ "$_WR_WAIT" = person ] || return 0
  case "$_WR_PID" in ''|*[!0-9]*) return 0 ;; esac
  kill -0 "$_WR_PID" 2>/dev/null || return 0
  [[ "$_WR_AT" < "$prompt" ]] && return 0
  [ -z "$(roster_open_names "$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")" \
    "$BIONIC_ROOT/.bionic/tmp/sweeper-$BIONIC_SID.state" "$BIONIC_SID" 2>/dev/null)" ] || return 0
  key="$(tick_digest_field "$(tick_digest_path "$BIONIC_ROOT" "$BIONIC_SID")" digest)"
  key="digest=${key:-at $_WR_AT}"
  said="$(stop_said_path "$BIONIC_ROOT" "$BIONIC_SID")" || return 0
  [ -f "$said" ] && [ ! -L "$said" ] && [ "$(cat "$said" 2>/dev/null)" = "$key" ] && return 0
  # Renamed in, never written through a link; a line that cannot be marked said is not said.
  [ -L "$said" ] && return 0
  tmp="$(mktemp "${said%/*}/.stop-said.XXXXXX" 2>/dev/null)" || return 0
  printf '%s\n' "$key" > "$tmp" 2>/dev/null && mv -f "$tmp" "$said" 2>/dev/null || { rm -f "$tmp"; return 0; }
  fold_say "$STOP_WATCH_LINE"
  return 1
}

# ─── the stop guard: the judgement of a TaskStop, its words and its roster writes ───
#
# hooks/stop.sh's TaskStop arm calls it with its directory, from which every printed fix path comes. A stop is
# irreversible: once engaged, the guard is closed and loud, and the person's order is the one override.
#
#   stop_guard <hook-dir>                 judges the stop in BIONIC_INPUT; 0 admits, a refusal exits 2
#   stop_guard_keys                       every refusal's key, one per line
#   stop_guard_say <key> [facts...]       sets SG_FACT, SG_FIX and SG_DETAIL; 2 with all three empty
#                                         for a key it does not know
#   stop_guard_refuse <key> [facts...]    says the key and refuses on exit2; never returns
#   stop_guard_unrostered_write <roster> <sid> <name> <why>   the closed row of an unrostered stop
#   stop_guard_reason_write <roster> <agent-id> <why>         the agent's latest row again, reason=<why>
#   stop_verdict_line <root> <sid> <sweeper> <name>           the landing verdict's line for one name
#   stop_agent_armed                      whether an agent's stop is one this session's walls judge

SG_FACT=""; SG_FIX=""; SG_DETAIL=""

stop_guard_keys() {
  printf '%s\n' deadline no-target no-transcript state-link unrecorded no-row ambiguous alias no-id
}

# The frame every refusal about the target shares: <fact> <fix> <hook-dir> <typed target> <reason line>...
# The fix it prints stays runnable as printed, so an empty target prints the placeholder.
_sg_frame() {
  local fact="$1" fix="$2" hook="$3" target="${4:-<agent-name-or-id>}" reasons="" line
  shift 4
  for line in "$@"; do reasons="${reasons}${line}
"; done
  SG_FACT="$fact"; SG_FIX="$fix"
  SG_DETAIL="${reasons}A stop is irreversible, and a wave is active.

This gate took its own look at the target. To read the whole evidence tier yourself:

Fix: bash ${hook}/stop-check.sh ${target}
     (pass each contracted deliverable path as a further argument)

If a human ordered this stop, it executes — record the order and stop again:
     bash ${hook}/stop-orders.sh order ${target}
A stop the human performs themselves does not reach this gate at all."
}

stop_guard_say() {  # <key> [facts...] -> SG_FACT, SG_FIX, SG_DETAIL
  local key="${1:-}"
  shift
  SG_FACT=""; SG_FIX=""; SG_DETAIL=""
  case "$key" in
    deadline)  # <hook-dir> <seconds>
      SG_FACT="the stop guard did not finish in ${2:-} s"; SG_FIX="stop again"
      SG_DETAIL="The stop guard had not judged this stop ${2:-} s after it began. The harness cancels a hook at its
registration's timeout and admits the call, so the guard refuses first: a stop it cannot judge is not made.

Nothing was stopped.

Fix: stop again. If a human ordered this stop, record the order and it executes without the look:
     bash ${1:-}/stop-orders.sh order <the agent>" ;;
    no-target)  # <hook-dir> <typed target>
      _sg_frame "this stop names no target" "name the agent to stop" "${1:-}" "${2:-}" \
        "The stop names no target: tool_input.task_id is empty." ;;
    no-transcript)  # <hook-dir> <typed target>
      _sg_frame "this stop carries no transcript path" "run /bionic:doctor" "${1:-}" "${2:-}" \
        "This stop request carries no usable transcript path, so its session's agents cannot be resolved." ;;
    state-link)  # <hook-dir> <typed target>
      _sg_frame "the state directory is a symlink" "remove that symlink" "${1:-}" "${2:-}" \
        "This repo's .bionic state directory is a symlink; nothing here will read through it." ;;
    unrecorded)  # <typed target> <roster> <state dir>
      SG_FACT="the stop could not be recorded"; SG_FIX="make the roster writable"
      SG_DETAIL="Target '${1:-}' is recorded as an unrostered stop, but the roster could not take the row for it:
    ${2:-}
The stop is the roster's to carry (the sweeper and the Patrol read the row), so it is not made while
the row cannot be written. Nothing was stopped.

Fix: make ${3:-} and the roster writable by this user, then stop again." ;;
    no-row)  # <hook-dir> <typed target>
      _sg_frame "this target is on no roster row of this session" "name a rostered agent or id" "${1:-}" "${2:-}" \
        "Target '${2:-}' is on no roster row of this session and wears no agent-address or" \
        "background-bash-task-id shape, so this gate cannot tell which Agent-tool dispatch," \
        "if any, it names (REQ-5, D8)." ;;
    ambiguous)  # <hook-dir> <typed target> <live rows> <name> <ids, one per line>
      _sg_frame "that name has more than one live row" "name the full agent id" "${1:-}" "${2:-}" \
        "Target '${2:-}' is ambiguous: ${3:-} rows of this session's roster are live for '${4:-}'." \
        "The agent ids they carry, each of which names exactly one of them:" \
        "$(printf '%s\n' "${5:-}" | sed 's/^/    /')" \
        "A name is an identity here, and two open contracts are carrying this one. The" \
        "@session- alias cannot separate them: it names the session that LAUNCHED an agent," \
        "and this is that session's own roster. Stop the one you mean by its agent id above," \
        "or land the row that is finished — its landing-swept marker frees the name." ;;
    alias)  # <hook-dir> <typed target> <name> <accepted spellings, one per line>
      _sg_frame "that alias is not accepted for this agent" "use the agent's own name" "${1:-}" "${2:-}" \
        "Target '${2:-}' is not an accepted alias for '${3:-}'." \
        "An alias suffix names the session that LAUNCHED the agent, spelled" \
        "@session-<first eight of that session's id>, and it is checked against that" \
        "session's own roster: the roster named here does not carry a row for '${3:-}'." \
        "A suffix naming any other session is a guess wearing an identity's shape." \
        "The spellings this gate accepts for it are:" \
        "${4:-}" ;;
    no-id)  # <hook-dir> <typed target> <name>
      _sg_frame "the session roster carries no id for it" "stop it yourself or order it" "${1:-}" "${2:-}" \
        "Target '${2:-}' is not on this session's register: the roster carries no agent id for '${3:-}'." \
        "An observation is a look at a particular agent's working log, and the log is filed" \
        "under its agent id — which a dispatch records on its roster row when the agent starts" \
        '(status `identified`), and which nothing else in this repo knows. Without it there is' \
        "no evidence channel for this target, so there is nothing that could discharge the stop." \
        "If this agent was launched outside bionic's dispatch, stop it yourself or record an order." ;;
    *) return 2 ;;
  esac
  return 0
}

stop_guard_refuse() {  # <key> [facts...] -> never returns; an unknown key refuses its own call
  stop_guard_say "$@"
  refuse exit2 stop "$SG_FACT" "$SG_FIX" "$SG_DETAIL"
}

# An orchestrator's recorded stop of an agent no roster saw, written as a closed row with reason= (waiver= would be a
# waived contract to the sweeper), so a second stop of the name meets the ordinary refusal. A new roster is mode 600.
stop_guard_unrostered_write() {  # <roster> <sid> <name> <why> -> 0 written; 1 not
  local roster="$1" row
  row=$(roster_row status=closed "session=$2" "name=$3" agent_id= \
    "launched_at=$(iso_now)" "reason=$4" plan=none) || return 1
  [ -n "$row" ] || return 1
  if [ ! -e "$roster" ]; then
    { roster_header >> "$roster"; } 2>/dev/null && chmod 600 "$roster" 2>/dev/null
  fi
  { printf '%s\n' "$row" >> "$roster"; } 2>/dev/null
}

# The verdict on a live agent's stop, its contract undelivered: its latest row again, reason= replaced and placed before
# tool_use_id= as `roster_row` writes it, in one append.
stop_guard_reason_write() {  # <roster> <agent-id> <why> -> 0 written; 1 not
  local roster="$1" row
  [ -f "$roster" ] && [ ! -L "$roster" ] && [ -w "$roster" ] || return 1
  row="$(roster_row_for_id "$roster" "$2" 2>/dev/null)" || return 1
  [ -n "$row" ] || return 1
  row="$(printf '%s\n' "$row" | SG_WHY="$3" awk -F'|' '
    { o = $1; put = 0
      for (i = 2; i <= NF; i++) {
        if (index($i, "reason=") == 1) continue
        if (!put && index($i, "tool_use_id=") == 1) { o = o "|reason=" ENVIRON["SG_WHY"]; put = 1 }
        o = o "|" $i
      }
      if (!put) o = o "|reason=" ENVIRON["SG_WHY"]
      print o }')"
  [ -n "$row" ] || return 1
  { printf '%s\n' "$row" >> "$roster"; } 2>/dev/null
}

# The sweeper's first verdict line for one name, asked in the root under the roster's session.
stop_verdict_line() {  # <root> <sid> <sweeper> <name> -> the line, or nothing
  local out
  out=$( cd "$1" 2>/dev/null || exit 9
         CLAUDE_CODE_SESSION_ID="$2" bash "$3" verdict "$4" 2>/dev/null )
  printf '%s\n' "$out" | grep -F 'landing-verdict/v1|' | head -1
}

# Judged only in an engaged session that has dispatched. A link on the roster's path is not followed: a repo would be
# choosing which session it belongs to.
stop_agent_armed() {  # -> 0 armed; 1 not
  [ -d "${BIONIC_ROOT:-}" ] || return 1
  [ "${BIONIC_ENGAGED:-}" = 1 ] || return 1
  [ ! -L "$BIONIC_ROOT/.bionic" ] && [ ! -L "$BIONIC_ROOT/.bionic/tmp" ] || return 1
  local roster="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
  [ ! -L "$roster" ] && [ -f "$roster" ]
}

# ─── stop_guard ───
#
# Open and silent before the engagement verdict, closed and loud after. A timer signals this shell at SG_DEADLINE_S,
# under the registration's timeout, and the handler refuses: a stop the guard cannot judge is not made. A live target
# with its contract undelivered is allowed, the verdict written on its row as reason=.
SG_DEADLINE_S=7
SG_DEADLINE_LIVE=0
SG_DEADLINE_PID=""
SG_ORDER_HONOURED=""
SG_HOOK_DIR=""
SG_ORDER_TTL_S=1800
SG_ORDER_SCHEMA="stop-order/v1"
SG_UNROSTERED_SCHEMA="stop-unrostered/v1"

sg_deadline_hit() {
  [ "$SG_DEADLINE_LIVE" = 1 ] || return 0
  SG_DEADLINE_LIVE=0
  if [ -n "$SG_ORDER_HONOURED" ]; then
    echo "STOP ORDERED (by ${ORDER_BY:-human}) — executing. The contract verdict was not read in time." >&2
    exit 0
  fi
  stop_guard_refuse deadline "$SG_HOOK_DIR" "$SG_DEADLINE_S"
}
# One field of the payload: `// empty`, errors silent.
_sg_jq() { printf '%s' "${BIONIC_INPUT:-}" | jq -r "$1 // empty" 2>/dev/null; }
sg_deadline_stop() {
  [ -z "$SG_DEADLINE_PID" ] || kill "$SG_DEADLINE_PID" 2>/dev/null
  return 0
}

# `<transcript-dir>/<session-id>/subagents`: a session stops only its own tasks.
_sg_subagents_dir() {  # <transcript-path>
  local tr="$1"
  [ -n "$tr" ] || return 1
  case "$tr" in *.jsonl) : ;; *) return 1 ;; esac
  printf '%s/subagents\n' "${tr%.jsonl}"
}

# A spawned tree's .bionic links to the main checkout's so a wave shares one plan tree; that one link
# is trusted when its target resolves under the parent of the git common dir, which a hostile repo
# cannot point at another repository's tree.
_sg_symlink_in_repo() {  # <repo> -> 0 iff $repo/.bionic resolves under this repo's own root
  local repo="$1" target common root
  target="$(cd "$repo/.bionic" 2>/dev/null && pwd -P)" || return 1
  common="$(git_common_dir "$repo")" || return 1
  root="$(cd "${common%/.git}" 2>/dev/null && pwd -P)" || return 1
  case "$target/" in "$root"/*) return 0 ;; *) return 1 ;; esac
}

# A repo controls its own .bionic contents, and a link at either level would let it choose which roster,
# orders and contracts this guard reads: refused, the stop with it, except the in-repo tree link above.
_sg_state_dir() {  # <repo> -> the state directory; nonzero if unsafe
  local repo="$1"
  if [ -L "$repo/.bionic" ]; then
    _sg_symlink_in_repo "$repo" || return 1
  fi
  [ -L "$repo/.bionic/tmp" ] && return 1
  printf '%s\n' "$repo/.bionic/tmp"
}

# One pass over this session's roster, by both keys: a name's last row is its current statement, while its id may sit
# on an earlier row. Only a confirmed or identified row lends an id. An unreadable roster is not read; ROSTER_UNREADABLE
# carries it to the closed side.
_sg_roster_walk() {  # <key-name>
  local key="$1" rows
  ROW_BY_ID=""; ROW_BY_NAME=""; ROW_WITH_ID=""
  [ -f "$ROSTER_FILE" ] || return 0
  [ -L "$ROSTER_FILE" ] && return 0
  [ -r "$ROSTER_FILE" ] || return 0
  rows="$(SG_WK="$key" SG_WV="roster-state/${ROSTER_VERSION}|" awk "$_ROSTER_OPEN_AWK"'
    index($0, ENVIRON["SG_WV"]) != 1 { next }
    {
      k = ENVIRON["SG_WK"]
      id = _roster_kv($0, "agent_id"); nm = _roster_kv($0, "name"); st = _roster_kv($0, "status")
      if (st == "confirmed" || st == "identified") {
        if (id != "" && id == k) by_id = $0
        if (id != "" && nm != "" && nm == k) with_id = $0
      }
      if (nm != "" && nm == k) by_name = $0
    }
    END { print by_id; print by_name; print with_id }' "$ROSTER_FILE" 2>/dev/null)"
  { IFS= read -r ROW_BY_ID; IFS= read -r ROW_BY_NAME; IFS= read -r ROW_WITH_ID; } <<< "$rows"
  return 0
}

# The contract's verdict, read once: a name that cleans to nothing would scope the sweeper to every
# row, so it is not asked.
_sg_take_verdict() {
  [ "$V_TAKEN" -eq 1 ] && return 0
  V_TAKEN=1
  [ -f "$SWEEPER" ] || return 0
  [ -n "$AGENT_NAME" ] || return 0
  case "$(printf '%s' "$AGENT_NAME" | tr -d '[:space:][:cntrl:]|')" in "") return 0 ;; esac
  local line
  line=$(stop_verdict_line "$BIONIC_ROOT" "$BIONIC_SID" "$SWEEPER" "$AGENT_NAME")
  [ -n "$line" ] || return 0
  V_STATE=$(line_field "$line" state)
  V_DETAIL=$(line_field "$line" detail)
  V_ACKED=$(line_field "$line" acked)
  return 0
}

# The one reader of the orders file: the first <schema> line naming one of the names, within SG_ORDER_TTL_S and at most
# a minute ahead (a skewed clock), into ORDER_LINE; 1 when none.
_sg_orders_current() {  # <schema> <name>... -> 0 and ORDER_LINE set · 1
  local schema="$1" f="$ORDERS_FILE" line t e now delta n ok
  shift
  ORDER_LINE=""
  [ -L "$f" ] && return 1
  [ -f "$f" ] || return 1
  now=$(date -u +%s)
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "${schema}|"*) : ;; *) continue ;; esac
    t=$(line_field "$line" target)
    [ -n "$t" ] || continue
    ok=0
    for n in "$@"; do [ -n "$n" ] && [ "$t" = "$n" ] && { ok=1; break; }; done
    [ "$ok" -eq 1 ] || continue
    e=$(line_field "$line" epoch)
    case "$e" in ''|*[!0-9]*) continue ;; esac
    delta=$((now - e))
    if [ "$delta" -le "$SG_ORDER_TTL_S" ] && [ "$delta" -ge -60 ]; then
      ORDER_LINE="$line"
      return 0
    fi
  done < "$f"
  return 1
}
# The person's order, matched on what was typed, the agent's name or its id; `by=` says on whose word.
_sg_order_current() {
  ORDER_BY=""
  _sg_orders_current "$SG_ORDER_SCHEMA" "$RAW" "$AGENT_NAME" "$AGENT_ID" || return 1
  ORDER_BY=$(line_field "$ORDER_LINE" by)
  case "$ORDER_BY" in human|patrol) : ;; *) ORDER_BY=human ;; esac
  return 0
}
# The orchestrator's unrostered record: honoured once, only for a name no roster of the project holds.
_sg_unrostered_current() {
  _sg_orders_current "$SG_UNROSTERED_SCHEMA" "$RAW" "$BASE" || return 1
  UNROSTERED_WHY=$(line_field "$ORDER_LINE" why)
  return 0
}
_sg_unrostered_anywhere() {  # -> 0 when no roster of the project has a row of the name
  [ -z "$(roster_sessions_with_name "$STATE_DIR" "$BASE")" ]
}

# An agent address: `name@session-xxxx`, or the transcript form `a<hex>` / `a<name>-<16hex>`.
_sg_address_shaped() {  # <typed> -> 0 if it wears an agent-address shape
  local t="$1"
  case "$t" in *@session-*) return 0 ;; esac
  grep -qE '^a[0-9a-f]+$' <<< "$t" && return 0
  grep -qE '^a.+-[0-9a-f]{16}$' <<< "$t" && return 0
  return 1
}

# A background shell's id: recorded as backgroundTaskId in the transcript, else `[bt]` and eight lowercase alphanumerics.
_sg_bash_task_shaped() {  # <typed> -> 0 if it is a recorded background-shell id or wears the shape
  if [ -n "${TRANSCRIPT:-}" ] && [ -f "$TRANSCRIPT" ] && [ ! -L "$TRANSCRIPT" ] \
     && grep -qF -- "\"backgroundTaskId\":\"$1\"" "$TRANSCRIPT" 2>/dev/null; then
    return 0
  fi
  grep -qE '^[bt][a-z0-9]{8}$' <<< "$1"
}

# The addresses the stop primitive takes for the name, one per roster carrying it, from the roster's filename.
_sg_accepted_addresses() {  # -> "    <name>@session-xxxxxxxx" per launcher, newline separated
  local sid out=""
  while IFS='|' read -r sid _; do
    [ -n "$sid" ] || continue
    out="${out}    ${BASE}@session-$(printf '%s' "$sid" | cut -c1-8)
"
  done <<< "$(roster_sessions_with_name "$STATE_DIR" "$BASE")"
  printf '%s' "$out"
}

# Standing is either fact, and neither needs a transcript: an agent-address shape, or a row of this
# session's roster. An unreadable roster grants standing and leaves the id unestablished, which lands
# on the closed side with the fact named.
_sg_has_standing() {
  _sg_address_shaped "$RAW" && return 0
  [ -n "$ROW_BY_NAME" ] && return 0
  [ -n "$ROSTER_UNREADABLE" ] && return 0
  return 1
}

stop_guard() {  # <hook-dir> -> 0 admits; a refusal exits 2
  SG_HOOK_DIR="$1"
  [ -d "$BIONIC_ROOT" ] || return 0
  [ "$BIONIC_ENGAGED" = 1 ] || return 0

  trap sg_deadline_hit ALRM
  trap sg_deadline_stop EXIT
  SG_DEADLINE_LIVE=1
  ( trap 'kill "$_sg_sp" 2>/dev/null; exit 0' TERM
    sleep "$SG_DEADLINE_S" & _sg_sp=$!
    wait "$_sg_sp" && kill -ALRM $$ 2>/dev/null
  ) >/dev/null 2>&1 </dev/null &
  SG_DEADLINE_PID=$!
  disown "$SG_DEADLINE_PID" 2>/dev/null || :

  RAW=$(_sg_jq '.tool_input.task_id')
  [ -n "$RAW" ] || stop_guard_refuse no-target "$SG_HOOK_DIR" "$RAW"

  TRANSCRIPT=$(_sg_jq '.transcript_path')
  SUB=$(_sg_subagents_dir "$TRANSCRIPT") || stop_guard_refuse no-transcript "$SG_HOOK_DIR" "$RAW"

  # The state directory first: resolution reads the roster, for the id and for an alias's launcher.
  STATE_DIR=$(_sg_state_dir "$BIONIC_ROOT") || stop_guard_refuse state-link "$SG_HOOK_DIR" "$RAW"

  BASE="${RAW%@*}"; [ -n "$BASE" ] || BASE="$RAW"
  ALIAS_SUFFIX=""
  case "$RAW" in *@*) ALIAS_SUFFIX="${RAW##*@}" ;; esac

  ROSTER_FILE="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")"
  ROW_BY_ID=""; ROW_BY_NAME=""; ROW_WITH_ID=""
  ROSTER_UNREADABLE=""
  [ -L "$ROSTER_FILE" ] && ROSTER_UNREADABLE=1
  [ -e "$ROSTER_FILE" ] && [ ! -r "$ROSTER_FILE" ] && ROSTER_UNREADABLE=1
  _sg_roster_walk "$BASE"

  # An id becomes the name its row carries, and the second walk is by that name. The row the id names
  # is kept: it is that row, and not the last row of its name, that the look and the contract read.
  TYPED_AS_ID=""
  TYPED_ROW=""
  if [ -n "$ROW_BY_ID" ]; then
    TYPED_AS_ID=1
    TYPED_ROW="$ROW_BY_ID"
    BASE=$(line_field "$ROW_BY_ID" name)
    _sg_roster_walk "$BASE"
  fi

  AGENT_NAME="$BASE"
  ROSTER_ROW="$ROW_BY_NAME"
  AGENT_ID=""
  [ -n "$ROW_WITH_ID" ] && AGENT_ID=$(line_field "$ROW_WITH_ID" agent_id)
  if [ -n "$TYPED_ROW" ]; then
    ROSTER_ROW="$TYPED_ROW"
    AGENT_ID=$(line_field "$TYPED_ROW" agent_id)
  fi

  # The order is read before standing: the refusal's own detail promises that an order executes.
  SWEEPER="${SG_HOOK_DIR}/session-sweeper.sh"
  ORDERS_FILE="$STATE_DIR/stop-orders-${BIONIC_SID}.state"
  V_TAKEN=0; V_STATE=""; V_DETAIL=""; V_ACKED=""
  ORDER_BY=""; ORDER_LINE=""; UNROSTERED_WHY=""
  if _sg_order_current; then
    SG_ORDER_HONOURED=1
    _sg_take_verdict
    if [ -z "$V_STATE" ]; then
      echo "STOP ORDERED (by ${ORDER_BY}) — executing. No contract row of this name is on the session roster." >&2
    elif [ "$V_STATE" = "MET" ] || [ "$V_STATE" = "WAIVED" ]; then
      echo "STOP ORDERED (by ${ORDER_BY}) — executing. Its contract stands ${V_STATE}: nothing is given up." >&2
    else
      echo "STOP ORDERED (by ${ORDER_BY}) — executing. Contract ${V_STATE}, giving up: ${V_DETAIL}" >&2
    fi
    return 0
  fi

  # THE ORCHESTRATOR'S UNROSTERED RECORD, only over a roster it can read and write. The deadline is
  # spent before the write, so a late alarm cannot refuse a stop whose row is on disk.
  if [ -z "$ROW_BY_NAME" ] && [ -z "$ROSTER_UNREADABLE" ] && [ -z "$TYPED_AS_ID" ] && _sg_unrostered_current && _sg_unrostered_anywhere; then
    SG_DEADLINE_LIVE=0
    stop_guard_unrostered_write "$ROSTER_FILE" "$BIONIC_SID" "$BASE" "$UNROSTERED_WHY" \
      || stop_guard_refuse unrecorded "$RAW" "$ROSTER_FILE" "$STATE_DIR"
    echo "STOP RECORDED (unrostered, by the orchestrator) — executing. Reason: ${UNROSTERED_WHY}" >&2
    return 0
  fi

  if ! _sg_has_standing; then
    if _sg_bash_task_shaped "$RAW"; then
      echo "PASSTHROUGH: '${RAW}' wears a background-bash-task-id shape and carries no agent metadata — not an Agent-tool dispatch this gate has standing to guard. The stop proceeds." >&2
      return 0
    fi
    stop_guard_refuse no-row "$SG_HOOK_DIR" "$RAW"
  fi

  # Two live rows of one name with different ids are ambiguous; an id names one row and is the way out.
  AMBIG_IDS=""
  [ -z "$TYPED_AS_ID" ] && AMBIG_IDS=$(live_ids_of_name "$BASE")
  AMBIG_N=0
  [ -n "$AMBIG_IDS" ] && AMBIG_N=$(printf '%s\n' "$AMBIG_IDS" | grep -c .)
  if [ "$AMBIG_N" -gt 1 ]; then
    stop_guard_refuse ambiguous "$SG_HOOK_DIR" "$RAW" "$AMBIG_N" "$BASE" "$AMBIG_IDS"
  fi

  # `name@session-<launcher>` IS AN ALIAS AND ONLY THAT: accepted when it is the row's recorded
  # teammate address, or when the launcher's own roster (matched by the printed eight-character prefix)
  # carries a row of the name.
  if [ -n "$ALIAS_SUFFIX" ]; then
    local teammate alias_ok=0 want af accepted
    teammate=$(line_field "$ROSTER_ROW" teammate_id)
    if [ -n "$teammate" ] && [ "$RAW" = "$teammate" ]; then
      alias_ok=1
    else
      case "$ALIAS_SUFFIX" in
        session-*)
          want="${ALIAS_SUFFIX#session-}"
          case "$want" in
            ''|*[!A-Za-z0-9-]*) : ;;
            *)
              for af in "$STATE_DIR"/roster-"$want"*.state; do
                [ -f "$af" ] || continue
                [ -L "$af" ] && continue
                grep -qF "|name=${BASE}|" "$af" || continue
                alias_ok=1
                break
              done
              ;;
          esac
          ;;
      esac
    fi
    if [ "$alias_ok" -eq 0 ]; then
      accepted=$(_sg_accepted_addresses)
      [ -n "$accepted" ] || accepted="    (no roster in this repo carries the name '${BASE}')
"
      stop_guard_refuse alias "$SG_HOOK_DIR" "$RAW" "$BASE" "${accepted%
}"
    fi
  fi

  # An ack, a waiver, or a MET over a row that declared a deliverable discharges; a MET over nothing declared is no
  # landing.
  _sg_take_verdict
  [ "$V_ACKED" = "yes" ] && return 0
  case "$V_STATE" in
    WAIVED) return 0 ;;
    MET)    [ -n "$(line_field "$ROSTER_ROW" deliverable)" ] && return 0 ;;
  esac

  # The look needs the agent id, and only a confirmed or identified row carries it.
  [ -n "$AGENT_ID" ] || stop_guard_refuse no-id "$SG_HOOK_DIR" "$RAW" "$AGENT_NAME"

  # THE LOOK, in process and by the agent id, so it lands on the row this guard resolved.
  OBSERVE_ROOT="$BIONIC_ROOT"
  OBSERVE_SESSION="$BIONIC_SID"
  OBSERVE_TRANSCRIPT="$TRANSCRIPT"
  OBSERVE_DOCS_ROOT="$(docs_root "$BIONIC_ROOT")"
  OBSERVE_ROSTER="$ROSTER_FILE"
  OBSERVE_PROGRESS_ARG=""
  OBSERVE_CLAIMS_ARG=""
  observe_agent "$AGENT_ID"
  LOOK="$(observe_look_line)"

  if [ "$OBS_CLASS" = "alive" ]; then
    # Allowed, and the verdict is the guard's own, never a word the caller supplied. A roster that
    # cannot take the row does not bring the refusal back: stderr says the verdict was not written.
    SG_DEADLINE_LIVE=0
    local why said
    why="unmet: deliverable ${OBS_DELIV_STATE}${OBS_DELIV_PATHS:+ — ${OBS_DELIV_PATHS}}; progress ${OBS_PROGRESS_STATE}"
    why="${why//|/ }"; why="${why//$'\n'/ }"; why="${why//$'\r'/ }"; why="${why//$'\t'/ }"
    if [ -z "$ROSTER_UNREADABLE" ] && stop_guard_reason_write "$ROSTER_FILE" "$AGENT_ID" "$why"; then
      said="its roster row records the verdict as reason=: ${why}"
    else
      said="the verdict could not be written to ${ROSTER_FILE}: ${why}"
    fi
    {
      echo "STOP ALLOWED — '${RAW}' (${AGENT_ID}) is ALIVE and its contract is undelivered; ${said}."
      echo "    working log:  ${OBS_LOG}"
      echo "    last write:   $(fmt_age "$OBS_LOG_AGE") ago, inside the declared cadence of ${OBS_CADENCE_S}s (${OBS_CADENCE_SOURCE})"
      echo "    progress:     ${OBS_PROGRESS_STATE}${OBS_PROGRESS:+ — ${OBS_PROGRESS}}"
      echo "    deliverable:  ${OBS_DELIV_STATE}${OBS_DELIV_PATHS:+ — ${OBS_DELIV_PATHS}}"
    } >&2
    return 0
  fi

  echo "STOP PERMITTED — ${AGENT_NAME} is ${OBS_CLASS}: ${LOOK}" >&2
  return 0
}
