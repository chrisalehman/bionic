#!/bin/bash
# payload/scripts/lib/release-early.sh — whether the release approval may be put yet, and which of the judge's refusals
# its decisions settle. Read by hooks/poker/plan.sh `release-approval` and by the tick, which says the early line
# beside its WAIT lines while an integrate row is open.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

# The one spelling of the line that says the page is early; release-approval exits by it (lib/refuse.sh).
RELEASE_EARLY_LINE='RELEASE-EARLY —'

_re_phys() {  # <path> -> its absolute physical path; rc 1 when its directory does not resolve
  local d
  case "$1" in */*) d="${1%/*}" ;; *) d=. ;; esac
  d="$(cd "${d:-/}" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s' "$d" "${1##*/}"
}

_re_ctx() {  # <plan as given> -> 0 and the CF_* context, or 1 and CF_ERR
  local bound="" lib
  CF_ERR=""
  CF_SID="${CLAUDE_CODE_SESSION_ID:-}"
  [ -n "$CF_SID" ] || { CF_ERR="no session key (CLAUDE_CODE_SESSION_ID is unset), and the release approval is a session's own run"; return 1; }
  CF_PLAN="$(_re_phys "$1")" || { CF_ERR="no plan at '$1'"; return 1; }
  CF_ROOT="$(project_root "${CF_PLAN%/*}" 2>/dev/null)"
  [ -n "$CF_ROOT" ] || { CF_ERR="'$1' is under no project root"; return 1; }
  bound="$(session_plan "$CF_ROOT" "$CF_SID" 2>/dev/null)" && bound="$(_re_phys "$bound" 2>/dev/null)" || bound=""
  [ "$bound" = "$CF_PLAN" ] || {
    CF_ERR="'$1' is not the run this session is bound to (${bound:-none}); the release approval checks the bound run"
    return 1
  }
  CF_HEAD="$(proof_branch_head "$CF_PLAN" "$CF_ROOT" 2>/dev/null)" || CF_HEAD=""
  case "$CF_HEAD" in
    [0-9a-f]*) : ;;
    *) CF_ERR="the plan's working branch names no commit, so there is no head to check"; return 1 ;;
  esac
  CF_HEAD8="${CF_HEAD:0:8}"
  lib="$(cd "${BIONIC_LIB:-${_bionic_loader_dir:-.}}" 2>/dev/null && pwd -P)"
  CF_POKER="$lib/../../hooks/session-poker.sh"
  [ -f "$CF_POKER" ] || { CF_ERR="no session-poker.sh at ${CF_POKER} to check the advances with"; return 1; }
  return 0
}

_re_poke() {  # <verb> <args...> -> the poker's output, stdout and stderr, run as this session in the run's root; its rc
  ( cd "$CF_ROOT" && exec env -u UNITS_LIVE_HEAD -u UNITS_READINGS_STATE CLAUDE_CODE_SESSION_ID="$CF_SID" \
      "${BASH:-bash}" "$CF_POKER" "$@" ) 2>&1
}

# The judgment of steps 6 to 8 as `judge 6 7 8` prints it. Inside the poker it is the judge verb's own function
# (hooks/poker/judge.sh poker_verb_judge) in a subshell of this process, so no second poker starts; elsewhere the poker
# is asked. The subshell clears the scheduler's state its caller holds, so the answer is a lone judge's.
_re_judge() {
  declare -F poker_verb_judge >/dev/null 2>&1 || { _re_poke judge 6 7 8; return; }
  ( cd "$CF_ROOT" || exit 2
    unset UNITS_LIVE_HEAD UNITS_READINGS_STATE UNITS_FACTS_STATE
    export CLAUDE_CODE_SESSION_ID="$CF_SID"
    PV_KEY=6 PV_CHECK=1
    poker_verb_judge 6 7 8 ) 2>&1
}

# Asks cheapest first: (1) an open auditor or critic, or a reader row past the release unregistered; (2) an owed
# reading unregistered at the head; (3) the advances to 6, 7 and 8, one ask of the judge.
_re_early() {  # -> 0 when the page may be put; 1 and RE_WHY on the first of the three facts that fails
  local roster ledger names n type st q head8 out rc line
  RE_WHY=""
  roster="$(roster_path "$CF_ROOT" "$CF_SID")"
  if [ -f "$roster" ] && [ ! -L "$roster" ]; then
    ledger="$(roster_ack_ledger "$roster")"
    names="$(roster_open_names "$roster" "$ledger" "$CF_SID")"
    while IFS= read -r n; do
      [ -n "$n" ] || continue
      type="$(CF_NM="$n" awk -v rpfx="roster-state/${ROSTER_SCHEMA_VERSION}|" '
        index($0, rpfx) != 1 { next }
        { np = split($0, p, "|"); nm = ""; st = ""
          for (i = 1; i <= np; i++) {
            if (substr(p[i], 1, 5) == "name=") nm = substr(p[i], 6)
            else if (substr(p[i], 1, 14) == "subagent_type=") st = substr(p[i], 15)
          }
          if (nm == ENVIRON["CF_NM"]) t = st }
        END { print t }' "$roster" 2>/dev/null)"
      case "$type" in
        *auditor|*critic) RE_WHY="reviewer $n open"; return 1 ;;
      esac
    done <<CF_OPEN
$names
CF_OPEN
  fi
  while IFS='	' read -r n st q; do
    case "$st:$q" in
      pending:unread|active:unread) RE_WHY="review row $n reads what landed after the release, and its review is not registered"; return 1 ;;
    esac
  done <<CF_POST
$(units_post_readers "$CF_PLAN" 2>/dev/null)
CF_POST
  # A failing reading is registered; its advance refuses it. The tick's answer is reused at this head.
  head8="$CF_HEAD8"
  if [ -n "${UNITS_READINGS_STATE:-}" ] && [ "${UNITS_LIVE_HEAD:-}" = "$CF_HEAD" ]; then
    st="$UNITS_READINGS_STATE"
  else
    st="$(_units_readings_state "$CF_PLAN")"
  fi
  if [ "$st" != covered ]; then
    q="$(printf '%s\n' "$st" | awk '{ n = split($0, a, /; /)
      for (i = 1; i <= n; i++) { split(a[i], f, " "); if (f[1] == "review" && (f[5] == "absent" || f[5] == "uncovered")) { print f[2]; exit } } }')"
    if [ -n "$q" ]; then RE_WHY="$q unregistered at $head8"; return 1; fi
    case "$st" in
      review" "*) : ;;
      *) RE_WHY="the reviews cannot be judged at $head8: $st"; return 1 ;;
    esac
  fi
  # Only the closing `judged <N> exit <rc>` line carries a step's code; a step not closed reads as 2.
  CF_SETTLE=""
  local judged b="" s x r
  local -a jo=() jr=()
  judged="$(_re_judge)"
  while IFS= read -r line; do
    case "$line" in
      "poker: judged "*) read -r _ _ s x r _ <<< "$line"
        case "$s" in [678]) [ -n "${jo[$s]+x}" ] || jo[s]="$b"; [ "$x" != exit ] || [ -n "${jr[$s]:-}" ] || jr[s]="$r" ;; esac
        b="" ;;
      *) b="$b$line"$'\n' ;;
    esac
  done <<< "$judged"
  for n in 6 7 8; do
    out="${jo[$n]:-}"; rc="${jr[$n]:-}"
    while [ "${out%$'\n'}" != "$out" ]; do out="${out%$'\n'}"; done
    [ -n "$rc" ] || { out="$judged"; rc=2; }
    [ "$rc" -eq 0 ] && continue
    CF_WORK=""
    _re_settles "$out" && continue
    [ -z "$CF_WORK" ] || { RE_WHY="$CF_WORK"; return 1; }
    line="$(printf '%s\n' "$out" | awk 'NF { print; exit }')"; line="${line#poker: }"
    RE_WHY="${line:-current $n --check exited $rc}"
    return 1
  done
  return 0
}

# The confirmation key of a tier-4 row, as walls.sh `keys_for_tier` names it.
_re_t4_confirm_key() {
  ( bionic_need walls.sh keys_for_tier || exit 1
    for _ck in $(keys_for_tier T4); do [ "$_ck" = evidence ] || { printf '%s' "$_ck"; break; }; done )
}

# A release-approval refusal's format, from judge.sh in a subshell.
_re_judge_line() {
  ( . "${CF_POKER%/*}/poker/judge.sh" >/dev/null 2>&1 && declare -F "$1" >/dev/null 2>&1 || exit 1
    "$1" )
}

# The evidence gate's spellings for an unanswered and a failing review, and its repair for a live criterion (%s the
# criterion), from walls.sh.
_re_walls() {  # <function> [<arg>]
  ( bionic_need walls.sh "$1" || exit 1
    "$@" )
}

# 0 when <line> is <format>, each %s any text and every other piece a literal.
_re_fmt_is() {
  local f="$1" l="$2" m='%s' p
  [ -n "$f" ] || return 1
  p="${f%%"$m"*}"
  case "$l" in "$p"*) l="${l#"$p"}" ;; *) return 1 ;; esac
  f="${f#"$p"}"
  while [ -n "$f" ]; do
    f="${f#"$m"}"
    [ -n "$f" ] || return 0
    case "$f" in
      *"$m"*) p="${f%%"$m"*}" ;;
      *) case "$l" in *"$f") return 0 ;; *) return 1 ;; esac ;;
    esac
    case "$l" in *"$p"*) l="${l#*"$p"}" ;; *) return 1 ;; esac
    f="${f#"$p"}"
  done
  [ -z "$l" ]
}

# A failed review is the page's to waive once the orchestrator has no act left that can pass it (lib/owed.sh).
_re_waiver() {  # <question> -> 0, its waiver appended to CF_SETTLE; 1 while work can pass the review, CF_WORK saying which
  ! CF_WORK="$(owed_review_said "$1" "$CF_PLAN" "$CF_ROOT")" || return 1
  CF_SETTLE="${CF_SETTLE}waive:$1"$'\n'
}

# _re_settles <a red check's output> -> 0 when every refusal is one the page settles, the items appended to
# CF_SETTLE: an unconfirmed or awaiting matrix row, a tier-4 row whose confirmation is a placeholder, a live criterion
# nothing discharged (`row:<AC>`); a failing reading (`waive:<q>`); a missing or stale release approval
# (`approve:release`); and the unproved regression, which no answer settles: the page names the follower's state
# in place of the release's ask. 1 on anything else, a failing reading the orchestrator can still pass included. Each refusal is known by its owner's format.
_re_settles() {
  local l q k judge=0 reading=0 any=0 held=0 unap stale rfact rfail live await
  local -a _cs_f=()
  unap="$(_re_judge_line cur8_unapproved_line)"; stale="$(_re_judge_line cur8_stale_line)"; await="$(_re_judge_line cur8_awaiting_line)"
  rfact="$(_re_walls eg_review_unanswered_fact)"; rfail="$(_re_walls eg_review_failing_line)"; live="$(_re_walls matrix_live_row_exit '%s')"
  while IFS= read -r l; do
    if { [ -n "$unap" ] && _re_fmt_is "poker: $unap" "$l"; } || { [ -n "$stale" ] && _re_fmt_is "poker: $stale" "$l"; }; then
      CF_SETTLE="${CF_SETTLE}approve:release"$'\n'; any=1; continue
    fi
    if [ -n "$await" ] && _re_fmt_is "$await" "$l"; then
      q="${l#"${await%%"%s"*}"}"; CF_SETTLE="${CF_SETTLE}row:${q%% *}"$'\n'; any=1; continue
    fi
    if [ -n "$rfact" ]; then
      case "$l" in "bionic: commit refused — $rfact "*) reading=1; any=1; continue ;; esac
    fi
    if [ "$reading" = 1 ] && [ -n "$rfail" ] && _re_fmt_is "$rfail" "$l"; then
      q="${l#- }"; q="${q%%:*}"; _re_waiver "$q" || return 1; continue
    fi
    case "$l" in
      "bionic: commit refused — the auditor has not confirmed "*)
        q="${l#bionic: commit refused — the auditor has not confirmed }"; q="${q%% *}"
        CF_SETTLE="${CF_SETTLE}row:$q"$'\n'; any=1 ;;
      "bionic: commit refused — "*" has placeholder "*" evidence (record what actually ran)")
        q="${l#bionic: commit refused — }"; k="${q#* has placeholder }"; k="${k%% evidence (*}"; q="${q%% *}"
        [ "$k" = "$(_re_t4_confirm_key)" ] || return 1
        CF_SETTLE="${CF_SETTLE}row:$q"$'\n'; any=1 ;;
      "bionic: commit refused — "*) [ -n "$live" ] || return 1; held=1 ;;
      "Fix: "*)
        [ "$held" = 1 ] || continue
        _re_fmt_is "Fix: $live" "$l" || return 1
        q="${l#"Fix: ${live%%"%s"*}"}"; q="${q%"${live#*"%s"}"}"
        [ -n "$q" ] || return 1
        CF_SETTLE="${CF_SETTLE}row:$q"$'\n'; any=1; held=0 ;;
      "bionic: "*) return 1 ;;
      "- "*) [ "$reading" = 1 ] && return 1 ;;
      "poker: current "*" --check: would refuse") : ;;
      "poker: REFUSED — the commit gate refused the plan with current: "*) [ "$held" = 0 ] || return 1 ;;
      "poker: REFUSED — current: "*", and these do not (facts_state):") judge=1; any=1 ;;
      "poker: REFUSED"*) return 1 ;;
      *"	"*)
        [ "$judge" = 1 ] || continue
        IFS='	' read -r -a _cs_f <<< "$l"
        case "${_cs_f[0]}" in
          review)
            [ "${_cs_f[4]:-}" = failing ] || return 1
            _re_waiver "${_cs_f[1]}" || return 1 ;;
          regression)
            [ "${_cs_f[1]:-}" = unproved ] || return 1 ;;
          *) return 1 ;;
        esac ;;
    esac
  done <<CF_CHECKED
$1
CF_CHECKED
  [ "$held" = 0 ] && [ "$any" = 1 ]
}

# release_early <plan> -> for the session's bound run: `RELEASE-EARLY — <reason>` when the first of the facts above
# fails, else one `settles: <key>` line per item the page settles with the person's decision; 0 either way, an
# ordinary answer. 1 and one line naming why when it could not ask. Runs in a subshell, so its globals stay its own.
release_early() (
  local plan="${1:-}"
  bionic_need owed.sh owed_list && bionic_need roster.sh roster_open_names && bionic_need units.sh units_post_readers \
    && bionic_need proof.sh proof_branch_head && bionic_need session.sh session_plan && bionic_need root.sh project_root \
    || { printf '%s\n' "$(bionic_unloaded "lib/owed.sh, lib/roster.sh, lib/units.sh, lib/proof.sh, lib/session.sh and lib/root.sh")"; exit 1; }
  [ -f "$plan" ] && [ -r "$plan" ] || { printf "no readable plan at '%s'\n" "$plan"; exit 1; }
  _re_ctx "$plan" || { printf '%s\n' "$CF_ERR"; exit 1; }
  if declare -F _proof_facts >/dev/null 2>&1; then _proof_facts "$CF_PLAN" >/dev/null 2>&1 || :; _proof_facts_libsum || :; fi
  ! bionic_need plan-read.sh plan_read_hold || plan_read_hold "$CF_PLAN" || :
  if ! _re_early; then printf '%s %s\n' "$RELEASE_EARLY_LINE" "$RE_WHY"; exit 0; fi
  printf '%s' "$CF_SETTLE" | awk 'NF && !seen[$0]++ { print "settles: " $0 }'
)
