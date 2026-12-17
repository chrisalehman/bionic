#!/bin/bash
# payload/scripts/close-out.sh — the Step 8/9 tail, performed and attested by one script.
#
#     close-out.sh <plan-path> run      perform the tail and write the two lifecycle blocks
#     close-out.sh <plan-path> check    report what `run` would do; change nothing
#     ... run|check --deployed <what> --verified <how> --monitored <how>   when the plan names a deploy_target
#
# Each act is idempotent by a readback of its own result; a delivered, archived run answers `already closed`.
# The gate is asked before the first act, of the facts the acts will write, and again after them while the run is
# open at 8, since a closed run is judged on no evidence; a refusal leaves the run at 8. Its dry sessions arm
# their own synthetic engagement: act 3 wipes this session's. The archive comes last, since it moves only a closed run.
# Bash 3.2. Executed, never sourced:  bash ${CLAUDE_PLUGIN_ROOT}/scripts/close-out.sh <plan> run
#
# [WALL: tests/close-out-1.test.sh, tests/close-out-3.test.sh, over tests/close-out.prelude.sh]

set -uo pipefail

# ─── Locating this payload
# No `dirname`: a script that needs coreutils to find itself dies on the half-broken machine it exists for.
_co_self_dir() {
  local self="${BASH_SOURCE[0]}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}
CO_SCRIPTS="$(cd "$(_co_self_dir)" && pwd -P)"
CO_LIB="$CO_SCRIPTS/lib"

# The libraries this script sources: a missing one has no report to print but this.
for _co_lib in loader.sh roots.sh root.sh run.sh plan.sh handoff.sh archive.sh patrol.sh units.sh proof.sh seal.sh; do
  if [ ! -f "${CO_LIB}/${_co_lib}" ]; then
    echo "close-out.sh: cannot find ${CO_LIB}/${_co_lib} — the payload looks incomplete." >&2
    echo "              reinstall with: claude plugin install bionic@bionic" >&2
    exit 2
  fi
done
# card.sh is executed, not sourced: it holds the one reading of inherited deferrals.
if [ ! -f "${CO_SCRIPTS}/card.sh" ]; then
  echo "close-out.sh: cannot find ${CO_SCRIPTS}/card.sh — the payload looks incomplete." >&2
  echo "              reinstall with: claude plugin install bionic@bionic" >&2
  exit 2
fi

# shellcheck source=/dev/null
. "${CO_LIB}/loader.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/roots.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/run.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/plan.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/handoff.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/archive.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/seal.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/patrol.sh"
# patrol.sh loads the clock only softly, so it is asked by name.
bionic_need time.sh _time_epoch
# shellcheck source=/dev/null
. "${CO_LIB}/units.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/proof.sh"
# shellcheck source=/dev/null
. "${CO_LIB}/scale.sh"
# owed.sh is optional: without it a run closes with no ledger, and nothing here can make a close refuse.
if [ -r "${CO_LIB}/owed.sh" ]; then
  # shellcheck source=/dev/null
  . "${CO_LIB}/owed.sh"
fi

# CO_SID: this session's id, read before `gate_ask` overrides it for its dry sessions; empty for a hand-run script.
CO_SID="${CLAUDE_CODE_SESSION_ID:-}"

# ─── Voice
# One line per act on stdout, refusals too: a captured report must hold its refusal.
say() { printf '%s\n' "$*"; }

# _co_refuse <sentence> -> the line, and exit 2; a refusal whose key is in CO_ORDINARY (lib/refuse.sh) exits 0, so its
# caller reads the line. Not `refuse`: lib/refuse.sh owns that name, for a five-argument renderer.
CO_ORDINARY=""
_co_refuse() {
  printf 'bionic: close-out refused — %s\n' "$*"
  co_hold "${CO_HOLD_SAYS:-close-out stopped}" "bionic: close-out refused — $*"
  if [ -n "$CO_ORDINARY" ] && bionic_need refuse.sh refuse_ordinary_exit; then exit "$(refuse_ordinary_exit "$CO_ORDINARY" 2)"; fi
  exit 2
}
# _co_held <what holds the merge, in a few words> <sentence> -> _co_refuse <sentence>, the words the ask's title
_co_held() {
  CO_HOLD_SAYS="$1"
  _co_refuse "$2"
}

# A refusal at Step 8 holds the run's merge: one `hold:merge` ask on the plan's register (lib/owed.sh), titled in a
# person's few words, its reply the printed line; a new refusal replaces it, the delivery closes it. `check` holds for
# its first refusal; a refusal inside a command substitution is a preview and opens nothing.
CO_HOLD=no
CO_HOLD_WHY=""
CO_HOLD_SAYS=""
# co_hold_sid -> CO_HOLD_SID: this script's session, else one stand-in a process; rc 1 when none can be made.
CO_HOLD_SID=""
co_hold_sid() {
  [ -z "$CO_HOLD_SID" ] || return 0
  if [ -n "$CO_SID" ]; then CO_HOLD_SID="$CO_SID"; return 0; fi
  bionic_need root.sh bionic_id && bionic_id && CO_HOLD_SID="closeout-${BIONIC_ID//./-}"
}
co_hold() {  # <what holds the merge, in a few words> <the printed line> -> always 0, prints nothing
  local r
  [ "$CO_HOLD" = yes ] && [ "${BASH_SUBSHELL:-0}" -eq 0 ] || return 0
  declare -F owed_open >/dev/null 2>&1 && co_hold_sid || return 0
  ! co_delivered_now || return 0
  r="$(OWED_ROOT="$ROOT" OWED_SID="$CO_HOLD_SID" OWED_PLAN="$PLAN" owed_list 2>/dev/null \
    | awk -F'\t' '$1 == "hold:merge" { print $4; exit }')"
  if [ -n "$r" ]; then
    [ "$r" = "$(printf '%s' "$2" | tr '|\t\r\n' '    ')" ] && return 0
    OWED_ROOT="$ROOT" OWED_SID="$CO_HOLD_SID" OWED_PLAN="$PLAN" owed_close hold:merge "close-out refused again" >/dev/null 2>&1
  fi
  OWED_ROOT="$ROOT" OWED_SID="$CO_HOLD_SID" OWED_PLAN="$PLAN" owed_open --answers - hold:merge "merge held: $1" "$2" >/dev/null 2>&1
  return 0
}
# co_delivered_now -> 0 when the log holds the delivery, read past the fold (co_hold's callers exit after).
co_delivered_now() {
  proof_hold_end
  [ "$(co_ask reader_q_step 2>/dev/null | sed -n 's/^state=//p')" = delivered ]
}
# co_hold_release -> always 0, prints nothing: the delivered run's merge is no longer held
co_hold_release() {
  [ "$CO_HOLD" = yes ] || return 0
  CO_HOLD=no
  declare -F owed_close >/dev/null 2>&1 && co_hold_sid || return 0
  OWED_ROOT="$ROOT" OWED_SID="$CO_HOLD_SID" OWED_PLAN="$PLAN" owed_close hold:merge "close-out delivered" >/dev/null 2>&1
  return 0
}
# co_would <line> [<what holds the merge>] -> the line said; the first one `check` reports is the refusal it holds for
co_would() {
  say "$1"
  [ -n "$CO_HOLD_WHY" ] || { CO_HOLD_WHY="$1"; CO_HOLD_SAYS="${2:-}"; }
}

usage() {
  echo "usage: close-out.sh <plan-path> run|check [--deployed <what> --verified <how> --monitored <how>]" >&2
  echo "       close-out.sh <plan-path> closed-form [<instant>]" >&2
  echo "       run          perform the Step 8/9 tail and write both lifecycle blocks" >&2
  echo "       check        report what run would do, and change nothing" >&2
  echo "       closed-form  print the closed handoff's resume point: and branch: lines, and change nothing" >&2
  echo "       --deployed, --verified, --monitored  what was deployed, how it was verified and how it is monitored," >&2
  echo "                    owed when the plan names a deploy_target and refused when it names none" >&2
}
# co_deploy_ask <deployed|verified|monitored> -> what that option asks for, in a person's words
co_deploy_ask() {
  case "$1" in deployed) printf 'what was deployed, and where' ;; verified) printf 'how the deploy was verified' ;; *) printf 'how the deploy is monitored' ;; esac
}

# ─── Arguments

PLAN="${1:-}"
VERB="${2:-}"
if [ -z "$PLAN" ] || [ -z "$VERB" ]; then
  usage
  _co_refuse "this call names no plan, or no verb — the verbs are run and check"
fi
CO_AT=""
# The three of a deploy are a person's words, each one field of the run's log, so a `|` or a line break is refused.
CO_DEPLOYED=""; CO_VERIFIED=""; CO_MONITORED=""; CO_DEPLOY_GIVEN=""
case "$VERB" in
  run|check)
    shift 2
    while [ $# -gt 0 ]; do
      case "$1" in
        --deployed|--verified|--monitored)
          [ $# -ge 2 ] || { usage; _co_refuse "$1 takes one word: $(co_deploy_ask "${1#--}")"; }
          case " $CO_DEPLOY_GIVEN " in *" ${1#--} "*) usage; _co_refuse "$1 is given twice" ;; esac
          case "$2" in *'|'*|*[[:cntrl:]]*) usage; _co_refuse "$1 holds a | or a line break, which the run's log cannot hold; write it without one" ;; esac
          CO_DEPLOY_GIVEN="${CO_DEPLOY_GIVEN:+$CO_DEPLOY_GIVEN }${1#--}"
          case "$1" in --deployed) CO_DEPLOYED="$2" ;; --verified) CO_VERIFIED="$2" ;; *) CO_MONITORED="$2" ;; esac
          shift 2 ;;
        *) usage; _co_refuse "$VERB takes no word '$1' — its options are --deployed, --verified and --monitored" ;;
      esac
    done
    ;;
  closed-form)
    [ $# -le 3 ] || { usage; _co_refuse "closed-form takes the plan and at most one instant"; }
    CO_AT="${3:-}"
    case "$CO_AT" in *[[:cntrl:]]*|*[[:space:]]*) usage; _co_refuse "closed-form's instant is one word" ;; esac
    ;;
  *)
    usage
    _co_refuse "unknown verb '$VERB' — the verbs are run, check and closed-form"
    ;;
esac
[ -f "$PLAN" ] || _co_refuse "no plan file at $PLAN"
# Absolutised without `dirname`, as this file locates itself.
case "$PLAN" in
  */*) _co_plan_dir="${PLAN%/*}" ;;
  *)   _co_plan_dir="." ;;
esac
PLAN="$(cd "$_co_plan_dir" 2>/dev/null && pwd -P)/${PLAN##*/}"
[ -f "$PLAN" ] || _co_refuse "no plan file at $PLAN"

# ─── Where everything is

PLANS_DIR="${PLAN%/*}"
ROOT="$(project_root "$PLANS_DIR")"
[ -n "$ROOT" ] || ROOT="$(project_root)"
[ -n "$ROOT" ] || _co_refuse "no project root above $PLAN"

DROOT="$(docs_root "$ROOT")"
TMP_DIR="$(tmp_root "$ROOT")"
EPIC_PLAN="$PLANS_DIR/epic.plan.md"
WAVE_SLUG="$(proof_plan_slug "$PLAN")"
WAVE_NUM="$(printf '%s' "$WAVE_SLUG" | sed -nE 's/^wave-([0-9]+).*/\1/p')"
CONT_REL="record/$WAVE_SLUG/continuation.md"
CONT="$DROOT/$CONT_REL"
NOW="$(date -u +%Y-%m-%dT%H:%MZ)"
TODAY="$(date -u +%Y-%m-%d)"

VERSION="$(plugin_version)"

# RELEASE -> the plan's `release:`, or nothing; never VERSION, the installed tool, which is not what shipped.
RELEASE="$(plan_frontmatter_get "$PLAN" release)"

# ─── The run, as the reader answers it
# Every fact of the run is a reader answer (lib/reader.sh over the run's log). The plan is read for its header and its
# rows' kinds, and never written.
_proof_reader_load || _co_refuse "the reader (lib/reader.sh) cannot be loaded from $CO_LIB, so the run's facts cannot be read"
# One `run` at a time: a lib/slots.sh lock in the record folder, which neither wipe nor archive moves.
CO_LOCK="$DROOT/record/$WAVE_SLUG/close.lock"
CO_LOCKED=no
co_lock_drop() {
  [ "$CO_LOCKED" = yes ] || return 0
  CO_LOCKED=no
  _slots_drop "${CO_LOCK%/*}" "$CO_LOCK"
}
# A short command: its process tree reads one fold of the log (proof_hold_begin), dropped at an append and at the exit.
# `run` never reads a caller's fold, which another close's appends leave stale.
[ "$VERB" != run ] || unset BIONIC_HELD
if proof_hold_begin; then trap 'proof_hold_end; co_lock_drop' EXIT; else trap 'co_lock_drop' EXIT; fi
co_ask() {  # <reader question's function> [args] -> its answer, over the kept fold of this run
  local q="$1"; shift
  _proof_ask "$PLAN" "$q" "$PLAN" "$@"
}
co_facts() {  # <event type> [<field>] -> the standing facts of that type, or that field of each; 2 unreadable
  _proof_facts_read "$PLAN" -F'|' -v t="$1" -v k="${2:-}" "$_READER_AWK"'ev() == t { if (k == "") print; else print line_kv(k) }'
}
co_step9_at() {  # -> the instant of the run's delivery, or nothing; 2 when the facts cannot be read
  _proof_facts_read "$PLAN" -F'|' "$_READER_AWK"'ev() == "step" && line_kv("n") == "9" { t = line_kv("at") } END { print t }'
}
# A failed fold reads as an empty run, so the continuation's reads take it in this shell first (co_heard).
CO_UNREAD="the run's facts could not be read, so nothing is written from them; run again: bash $0 $PLAN $VERB"
co_heard() { _proof_facts "$PLAN" >/dev/null || _co_refuse "$CO_UNREAD"; }

INTEGRATION="$(plan_integration_branch "$PLAN")"
WORKING="$(plan_working_branch "$PLAN")"

co_lock_take() {  # -> 0 held; else says closed or closing, exit 0
  local s
  bionic_need slots.sh _slots_take_one || _co_refuse "$CO_LIB/slots.sh, the close's lock, cannot be loaded — nothing was done"
  mkdir -p "${CO_LOCK%/*}" 2>/dev/null || _co_refuse "${CO_LOCK%/*}, the folder of the close's lock, cannot be made — nothing was done"
  if _slots_take_one "${CO_LOCK%/*}" "$CO_LOCK" "$$" close; then CO_LOCKED=yes; return 0; fi
  s="$(co_ask reader_q_step 2>/dev/null | sed -n 's/^state=//p')"
  if [ "$s" = delivered ]; then say "already closed"
  else say "closing — another close of $WAVE_SLUG holds $CO_LOCK (pid $(_slots_pid_of "$CO_LOCK")); nothing was done"; fi
  exit 0
}
[ "$VERB" != run ] || co_lock_take

# `run` closes at Step 8 only: below it the gate would judge a step this script never writes; above it nothing is left.
CO_STEP="$(co_ask reader_q_step)" || _co_refuse "$CO_UNREAD"
CURRENT="$(printf '%s\n' "$CO_STEP" | sed -n 's/^n=//p')"
CO_STATE="$(printf '%s\n' "$CO_STEP" | sed -n 's/^state=//p')"
STEP_REFUSAL="the run is at Step ${CURRENT:-<none>} — advance it to Step 8 first"
[ "$CURRENT" != 8 ] || [ "$VERB" = closed-form ] || CO_HOLD=yes

# A parked run (lib/run.sh `plan_parked_why`) is closed without the merge act; its records say parked, where and why.
PARKED_WHY=""
PARKED=no
if PARKED_WHY="$(plan_parked_why "$PLAN")"; then PARKED=yes; fi

# The scale's branch cell shapes the census; its integrate cell says how a branch awaiting its pull request reads.
CO_SCALE="$(plan_frontmatter_get "$PLAN" scale)"
scale_cell "$CO_SCALE" branch >/dev/null 2>&1 || CO_SCALE=wave

# The merge is read, never made (lib/line.sh `line_merge_seen`); the tail runs once it says merged.
CO_INTEGRATE="$(scale_cell "$CO_SCALE" integrate 2>/dev/null)" || CO_INTEGRATE=pr
# co_pr_owed -> 0 when the act is `pr` and the working branch exists, not yet reachable from the integration branch
co_pr_owed() {
  [ "$CO_INTEGRATE" = pr ] || return 1
  git -C "$ROOT" rev-parse --verify -q "refs/heads/$WORKING" >/dev/null 2>&1 || return 1
  ! git -C "$ROOT" merge-base --is-ancestor "$WORKING" "$INTEGRATION" 2>/dev/null
}
# co_into -> `merged`, or `to be pulled` while the pull request is owed and no merge was read
co_into() { if [ -z "${CO_MERGE_COMMIT:-}" ] && co_pr_owed; then printf 'to be pulled'; else printf 'merged'; fi; }
# The closed form's two lines, which session-poker.sh `handoff` prints too, through `closed-form`.
co_resume_point() {
  if [ "$PARKED" = yes ]; then
    printf 'resume point: PARKED on %s @ %s — %s' "$WORKING" "$(git -C "$ROOT" rev-parse --short "$WORKING" 2>/dev/null || printf '?')" "$PARKED_WHY"
  else
    # The instant asked for, else the delivery fact's, else the minute close-out holds.
    local at="${CO_AT:-}"
    [ -n "$at" ] || at="$(co_step9_at 2>/dev/null)" || at=""
    [ -n "$at" ] || at="$NOW"
    printf 'resume point: NONE — DELIVERED at %s; %s @ %s.' "$at" "$INTEGRATION" "$(git -C "$ROOT" rev-parse --short "$INTEGRATION" 2>/dev/null || printf '?')"
  fi
}
co_branch_line() {
  if [ "$PARKED" = yes ]; then printf 'branch: %s kept, not merged into %s; its worktrees are kept.' "$WORKING" "$INTEGRATION"
  else printf 'branch: %s %s into %s.' "$WORKING" "$(co_into)" "$INTEGRATION"; fi
}

# `closed-form [<instant>]`: the two lines, read-only; the instant is the argument, else the delivery's, else `?`.
if [ "$VERB" = closed-form ]; then
  INTEGRATION="${INTEGRATION:-(none named)}"; WORKING="${WORKING:-(none named)}"
  NOW="$CO_AT"
  if [ -z "$NOW" ]; then
    NOW="$(co_step9_at)"
    case "$NOW" in [0-9][0-9][0-9][0-9]-*) : ;; *) NOW="?" ;; esac
  fi
  printf '%s\n%s\n' "$(co_resume_point)" "$(co_branch_line)"
  exit 0
fi

# ─── Preflight
# A closed run is answered before any tool is looked for, so a second call works where jq has since gone.
# `run` finishes the archive of a delivered run with no `archived=`, whose archive refused, and of a delivered or
# abandoned run whose list moves a file the archive lacks: a close before this one left its working records.
co_unarchived() {
  local l kind a b
  [ "$PARKED" = no ] || return 1
  case "$PLAN" in "$DROOT"/plans/*) ;; *) return 1 ;; esac
  case $'\n'"$CO_STEP" in *$'\n'archived=*) ;; *) [ "$CO_STATE" = abandoned ] || return 0 ;; esac
  l="$(archive_list "$PLAN" 2>/dev/null)" || return 0
  while IFS=$'\t' read -r kind a b; do [ "$kind" != move ] || [ -e "$b" ] || return 0; done <<< "$l"
  return 1
}
if [ "$CO_STATE" = delivered ] || [ "$CO_STATE" = abandoned ]; then
  co_unarchived || { say "already closed"; exit 0; }
  [ "$VERB" = run ] || { say "already closed, its archive unfinished: bash $0 $PLAN run finishes it"; exit 0; }
fi

command -v git >/dev/null 2>&1 || _co_refuse "git is not on PATH"
[ "$CO_STATE" = delivered ] || [ "$CO_STATE" = abandoned ] || command -v jq >/dev/null 2>&1 || _co_refuse "jq is not on PATH — the gate dry-run cannot be built without it"
[ -n "$INTEGRATION" ] || _co_refuse "the plan names no integration-branch:; add 'integration-branch: <branch>' to the plan's header"
[ -n "$WORKING" ]     || _co_refuse "the plan names no working-branch:; add 'working-branch: <branch>' to the plan's header"

# The archive's binding is checked before the first act, while nothing is done.
BINDING_LINE="$(archive_binding_check "$ROOT" "$PLAN")"
if [ -n "$BINDING_LINE" ]; then
  say "$BINDING_LINE"
  exit 2
fi

# ─── Act 1: merge

MERGE_LINE=""
# co_parked_merge_line -> the merge line of a parked plan: where the work is, unmerged
co_parked_merge_line() {
  printf 'parked on %s @ %s — not merged into %s (%s)' "$WORKING" "$(git -C "$ROOT" rev-parse --short "$WORKING" 2>/dev/null || printf '?')" "$INTEGRATION" "$PARKED_WHY"
}
# co_merge_read -> lib/line.sh `line_merge_seen`'s reading, after its fetch: CO_MERGE_RC (0 merged, 1 not, 3 the request
# closed unmerged, 2 unread), CO_MERGE_COMMIT (empty unless merged), CO_MERGE_REF, CO_MERGE_WHY, CO_MERGE_WS (short)
CO_MERGE_RC=2; CO_MERGE_COMMIT=""; CO_MERGE_REF=""; CO_MERGE_WHY=""; CO_MERGE_WS=""
co_merge_read() {
  local out c
  CO_MERGE_COMMIT=""; CO_MERGE_WS="$(git -C "$ROOT" rev-parse --short "refs/heads/$WORKING" 2>/dev/null)"
  if bionic_need line.sh line_merge_seen; then
    out="$(line_merge_seen "$PLAN" "$ROOT" --fetch)"; CO_MERGE_RC=$?
  else
    out="$(printf 'unread\t-\t%s\t%s/line.sh, the merge'"'"'s reader, cannot be loaded' "$INTEGRATION" "$CO_LIB")"; CO_MERGE_RC=2
  fi
  c="$(printf '%s' "$out" | cut -f2)"
  CO_MERGE_REF="$(printf '%s' "$out" | cut -f3)"; CO_MERGE_WHY="$(printf '%s' "$out" | cut -f4-)"
  [ "$CO_MERGE_RC" -ne 0 ] || CO_MERGE_COMMIT="$c"
  [ -n "$CO_MERGE_REF" ] && [ "$CO_MERGE_REF" != - ] || CO_MERGE_REF="$INTEGRATION"
  # An open correction owes the release another merge, so this one is not the last.
  c="$(co_open_rows correction)"
  [ "$CO_MERGE_RC" -ne 0 ] || [ -z "$c" ] || { CO_MERGE_RC=1; CO_MERGE_COMMIT=""; CO_MERGE_WHY="correction $c"; }
  return 0
}
# co_merge_verdict -> the merge line: what merged it, or `WOULD REFUSE — ` and why nothing has; rc 0 merged, 1 not
co_merge_verdict() {
  local short
  short="$(git -C "$ROOT" rev-parse --short "$CO_MERGE_COMMIT" 2>/dev/null || printf '%s' "${CO_MERGE_COMMIT:0:7}")"
  case "$CO_MERGE_RC|$CO_MERGE_WHY" in
    0\|reached) printf '%s @ %s reachable from %s @ %s' "$WORKING" "${CO_MERGE_WS:-?}" "$CO_MERGE_REF" "$short" ;;
    0\|host\ *) printf '%s @ %s merged into %s by the pull request %s as %s' "$WORKING" "${CO_MERGE_WS:-?}" "$CO_MERGE_REF" "${CO_MERGE_WHY#host }" "$short" ;;
    1\|correction\ *) printf 'WOULD REFUSE — %s @ %s is merged, and the correction row %s stands open: the close waits for it to land and its request to merge, or for it to be dropped' "$WORKING" "${CO_MERGE_WS:-?}" "${CO_MERGE_WHY#correction }"; return 1 ;;
    1\|*) printf 'WOULD REFUSE — %s @ %s is not reachable from %s (%s)' "$WORKING" "${CO_MERGE_WS:-?}" "$CO_MERGE_REF" "$CO_MERGE_WHY"; return 1 ;;
    3\|*) printf 'WOULD REFUSE — %s @ %s is not merged: %s; reopen it, or park the run with a ## Wake Note' "$WORKING" "${CO_MERGE_WS:-?}" "$CO_MERGE_WHY"; return 1 ;;
    *) printf 'WOULD REFUSE — whether %s @ %s is merged cannot be read: %s' "$WORKING" "${CO_MERGE_WS:-?}" "$CO_MERGE_WHY"; return 1 ;;
  esac
}
# co_merge_holds -> a merge not seen, in the ask title's few words
co_merge_holds() {
  case "$CO_MERGE_RC" in
    1) case "$CO_MERGE_WHY" in "correction "*) printf 'a correction row stands open' ;; *) printf 'the working branch is not merged' ;; esac ;;
    3) printf 'the pull request was closed unmerged' ;;
    *) printf 'the merge cannot be read' ;;
  esac
}
act_merge() {
  local verdict
  git -C "$ROOT" rev-parse --verify -q "refs/heads/$WORKING" >/dev/null 2>&1 \
    || _co_refuse "the plan's working-branch '$WORKING' is not a branch in $ROOT"
  co_merge_read
  if verdict="$(co_merge_verdict)"; then
    MERGE_LINE="$verdict"
    return 0
  fi
  # Not merged yet is an ordinary answer; a request closed unmerged, or a merge not read, is a refusal.
  [ "$CO_MERGE_RC" != 1 ] || CO_ORDINARY=close-out
  _co_held "$(co_merge_holds)" "${verdict#WOULD REFUSE — } — the tail runs once the merge is seen"
}

# co_tag_merge <run|check> -> TAG_LINE: the release tagged at the merge commit and pushed, as lib/line.sh
# `line_tag_merge` decides, before any row lands. A tag not made is said; one that cannot be pushed holds the close.
TAG_LINE=""; TAG_RC=0
co_tag_merge() {
  local out rc c why flag=""
  [ "${1:-run}" != check ] || flag=--check
  [ -n "$CO_MERGE_COMMIT" ] || { TAG_LINE="none — no merge was read, so there is no commit to tag"; return 0; }
  if ! bionic_need line.sh line_tag_merge; then
    TAG_LINE="none — $CO_LIB/line.sh, the tag's writer, cannot be loaded"; return 0
  fi
  why="the release tag was not pushed"
  if c="$(line_tag_commit "$PLAN" "$ROOT" "$CO_MERGE_COMMIT")"; then
    out="$(line_tag_merge "$PLAN" "$ROOT" "$c" $flag)"; rc=$?
  else
    out="held	-	$c"; rc=2; why="the release's last pull request is not merged, or its state is not read"
  fi
  TAG_LINE="$(printf '%s' "$out" | cut -f3-)"
  TAG_RC="$rc"
  [ "$rc" -ne 2 ] || [ -n "$flag" ] || _co_held "$why" "$TAG_LINE — nothing was moved"
  return 0
}

# ─── Act 1b: the rows the merge lands
# The open `integrate` and `close` rows land with the merge: one `published` event each at its commit (lib/line.sh
# `line_published_event`); a build row does not. `run` refuses unless the session is bound to the plan.
LANDS_LINE=""
co_lands_rows() { co_open_rows integrate close; }  # -> the open integrate and close rows' ids
co_open_rows() {  # <kind>... -> the open rows of those kinds, ids space-joined, in table order; nothing when none
  # Open: no landing fact, and not dropped by the rows' one answer (units_rows); the kind is the row's cell.
  units_rows "$PLAN" 2>/dev/null | CO_SHUT=" $(co_facts published row | tr '\n' ' ') " awk -F'\t' -v k=" $* " '
    index(k, " " $3 " ") && $10 != "dropped" && !index(ENVIRON["CO_SHUT"], " " $1 " ") { printf "%s%s", (n++ ? " " : ""), $1 }
    END { if (n) print "" }'
}
co_lands_refusal() {  # <rows> -> why this session cannot land them, or nothing
  local rows="$1" run bound
  [ -n "$rows" ] || return 0
  if [ -z "$CO_SID" ]; then
    printf 'rows %s cannot be landed: no session key (CLAUDE_CODE_SESSION_ID), and close-out lands rows only of the plan its session is bound to — run close-out from the session bound to %s' "$rows" "$PLAN"
    return 0
  fi
  run="$(session_run "$ROOT" "$CO_SID" 2>/dev/null)" || :
  bound=""
  case "$run" in 'bound-open '*) bound="${run#bound-open }" ;; esac
  [ -z "$bound" ] || bound="$(cd "${bound%/*}" 2>/dev/null && pwd -P)/${bound##*/}"
  if [ "$bound" != "$PLAN" ]; then
    printf 'rows %s cannot be landed: this session (%s) is not bound to this open run (%s), and close-out lands rows only of the plan its session is bound to — bind %s first' "$rows" "$CO_SID" "${run:-none}" "$PLAN"
  fi
  return 0
}
# co_rows_out -> returns while no row has a live writer (lib/patrol.sh `patrol_rows_out`, asked in a subshell, whose
# reader would replace `gate_ask`); else refuses before the first act, naming each row and writer.
co_rows_out() {
  local held said
  held="$(patrol_rows_out "$PLAN")" \
    || _co_held "who is out cannot be read" "the rows of $PLAN or the rosters that hold them cannot be read, so whether a writer is out is unknown — nothing was done"
  [ -n "$held" ] || return 0
  said="$(printf '%s\n' "$held" | awk -F'\t' '$1 != "" { printf "%s%s (%s on roster %s)", (n++ ? ", " : ""), $1, $2, substr($3, 1, 8) }')"
  _co_held "rows of the run are out" "rows out: $said — the close runs once each writer is acked or gone; $(patrol_rows_out_stop "$(plugin_root)/hooks/stop-orders.sh") — nothing was done"
}
# co_lands_open <rows> -> the close rows among them whose named record does not stand (lib/units.sh
# `units_record_stands`): a close row is finished by its record. One that names none lands with the merge.
co_lands_open() {
  local id files out=""
  while IFS=$'\t' read -r id files; do
    [ -n "$id" ] || continue
    units_record_stands "$PLAN" "$id" "$files" "$ROOT" "$DROOT"; [ "$?" != 1 ] || out="$out${out:+ }$id"
  done <<< "$(units_rows "$PLAN" 2>/dev/null | CO_ROWS=" $1 " awk -F'\t' '$3 == "close" && index(ENVIRON["CO_ROWS"], " " $1 " ") { print $1 "\t" $9 }')"
  printf '%s' "$out"
}
co_lands_said() {  # <rows landed> <rows left open> <where> [after] -> the rows-landed line's words
  if [ -n "$1" ]; then printf '%s at %s' "$1" "$3"; else printf 'none'; fi
  [ -z "$2" ] || if [ -n "${4:-}" ]; then printf '; %s left open — no record it names stands' "$2"
  else printf '; %s after the continuation, once a record it names stands' "$2"; fi
}
# A close row's record is often the continuation, so rows land twice: at the merge and after the continuation.
CO_LANDS_OPEN=""
act_lands() {  # <rows> [after] -> each landed at the merge commit, a close row once its record stands; LANDS_LINE
  local rows="$1" after="${2:-}" id ih left open landed=""
  CO_LANDS_OPEN=""
  if [ -z "$rows" ]; then
    LANDS_LINE="none — no open integrate or close row"
    return 0
  fi
  ih="$CO_MERGE_COMMIT"
  [ -n "$ih" ] || _co_refuse "no merge was read, so rows $rows have no commit to land at"
  bionic_need line.sh line_published_event || _co_refuse "rows $rows cannot be landed: $CO_LIB/line.sh, the landing record's writer, cannot be loaded"
  open="$(co_lands_open "$rows")"
  for id in $rows; do
    case " $open " in *" $id "*) continue ;; esac
    line_published_event "$PLAN" "row=$id" "commit=$ih" kind=close by=close-out why=merged >/dev/null \
      || _co_refuse "the landing of $id cannot be written to the run's log — rows before it are landed; run close-out again"
    landed="$landed${landed:+ }$id"
  done
  # The readback: asked, not assumed.
  left="$(co_lands_rows)"
  [ "$left" = "$open" ] || _co_refuse "rows ${left:-none} read open after the landings were written, where only ${open:-none} should — the run's log is not as written"
  CO_LANDS_OPEN="$open"
  LANDS_LINE="$(co_lands_said "$landed" "$open" "$CO_MERGE_REF @ $(git -C "$ROOT" rev-parse --short "$ih" 2>/dev/null)" "$after")"
}

# ─── Act 2: the run's task branches
# Read from each tree fact's branch=, which a removed tree keeps; an unmerged branch is kept, its commits' only copy.
WT_LINE=""
co_trees() {
  _proof_facts_read "$PLAN" -F'|' "$_READER_AWK"'ev() == "tree" && line_kv("branch") != "" {
    p = line_kv("path"); sub(/\/$/, "", p); if (p == "—") p = ""; print line_kv("row") "\t" line_kv("branch") "\t" p }'
}
# A working branch git cannot read holds none.
co_heads() {
  local m=""
  [ "${1:-}" != --merged ] || { m="--merged=$WORKING"; shift; }
  [ $# -gt 0 ] || { printf ' '; return 0; }
  printf ' %s ' "$(git -C "$ROOT" for-each-ref ${m:+"$m"} --format='%(refname)' $(printf 'refs/heads/%s ' "$@") 2>/dev/null | tr '\n' ' ')"
}
# Read once: no act before the deletion moves a task branch.
CO_CENSUS=no CO_TREES="" CO_WT_ALL="" CO_WT_MERGED="" CO_WT_KEPT=""
co_census() {
  local names have merged b
  [ "$CO_CENSUS" = no ] || return 0
  CO_CENSUS=yes
  CO_TREES="$(co_trees)" || _co_refuse "$CO_UNREAD"
  names="$(printf '%s\n' "$CO_TREES" | awk -F'\t' '$2 != "" && !s[$2]++ { print $2 }' | tr '\n' ' ')"
  have="$(co_heads $names)"
  merged="$(co_heads --merged $names)"
  for b in $names; do
    case "$have" in *" refs/heads/$b "*) ;; *) continue ;; esac
    CO_WT_ALL="${CO_WT_ALL:+$CO_WT_ALL }$b"
    case "$merged" in
      *" refs/heads/$b "*) CO_WT_MERGED="${CO_WT_MERGED:+$CO_WT_MERGED }$b" ;;
      *) CO_WT_KEPT="${CO_WT_KEPT:+$CO_WT_KEPT }$b" ;;
    esac
  done
}
co_kept_said() {
  [ -z "$CO_WT_KEPT" ] || printf '; kept, not merged into %s: %s' "$WORKING" "$(printf '%s' "$CO_WT_KEPT" | sed 's/ /, /g')"
}

act_worktrees() {
  local b t left
  co_census
  if [ -n "$CO_WT_MERGED" ]; then
    # Git will not delete a checked-out branch, so its tree goes first.
    while IFS=$'\t' read -r t b; do
      case " $CO_WT_MERGED " in *" ${b#refs/heads/} "*) ;; *) continue ;; esac
      [ "$t" = "$ROOT" ] || bash "$CO_SCRIPTS/spawn-worktree.sh" remove "$t" >/dev/null 2>&1 || true
    done <<< "$(git -C "$ROOT" worktree list --porcelain 2>/dev/null | awk '/^worktree / { t = substr($0, 10) } /^branch / { print t "\t" substr($0, 8) }')"
    git -C "$ROOT" branch -D $CO_WT_MERGED >/dev/null 2>&1
    left="$(co_heads $CO_WT_MERGED | sed -E 's#refs/heads/##g; s/^ +//; s/ +$//')"
    [ -z "$left" ] || _co_refuse "$left survived its deletion — the branch is still in $ROOT"
  fi
  WT_LINE="$(printf '%s' "${CO_WT_MERGED:-none}" | sed 's/ /, /g')$(co_kept_said)"
}

# Read from the fetched ref, at no host call; the close deletes no branch on the host.
HOST_LINE=""
co_host_branch() {
  if git -C "$ROOT" rev-parse --verify -q "refs/remotes/origin/$WORKING" >/dev/null 2>&1; then
    HOST_LINE="$WORKING remains on origin, merged into $INTEGRATION — the close deletes no branch on the host; delete it there when it is no longer wanted"
  else
    HOST_LINE="none — origin holds no $WORKING as last fetched"
  fi
}

# After the wipe, which removes the landing trees.
PRUNE_LINE=""
act_prune() {
  local out n
  if out="$(git -C "$ROOT" worktree prune -v ${1:+"$1"} 2>&1)"; then
    n="$(printf '%s\n' "$out" | /usr/bin/grep -c '^Removing ')"
    PRUNE_LINE="$n dead worktree entr$([ "$n" = 1 ] && echo y || echo ies)"
  else
    PRUNE_LINE="not pruned — git worktree prune failed: $(printf '%s' "$out" | head -n 1)"
  fi
}

# ─── Before act 3: orphans, and what the wipe would take
#
# A detached suite run (booked.sh --detach) alive with no `<log>.rc` under `<tmp>/runs` is an orphan: `run` stops it
# through `session-poker.sh stop-run` and names it with its last progress line; `check` names it. Nothing is refused.
#
co_poker() { printf '%s/hooks/session-poker.sh' "$(plugin_root)"; }
# The hand-holds: `landing-report --hand-holds` over the window from the plan's approval to `delivered:`, read
# finally after it (co_hand_holds_last); unreadable, a sentence.
CO_HH_LINE=""
co_hand_holds() {  # -> sets CO_HH_LINE
  local out
  out="$(cd "$ROOT" && bash "$(co_poker)" landing-report --hand-holds "$PLAN" 2>/dev/null | /usr/bin/grep '^hand-holds: ' | head -n 1)" || out=""
  if [ -n "$out" ]; then CO_HH_LINE="$out"
  else CO_HH_LINE="hand-holds: not read — session-poker.sh landing-report --hand-holds $PLAN could not be read"; fi
}
# The hand acts: per kind, its count and each distinct reason once; none, no section.
CO_HA_LINES=""
CO_HA_READ=no
co_hand_acts() {  # -> CO_HA_LINES: `hand act: <kind> · <n> · <reasons>` per kind, or a failed read's sentence
  CO_HA_READ=yes
  CO_HA_LINES="$(reader_kept_read "$PLAN" lists '
    $1 != "hand" { next }
    { k = (line_kv("ev") == "published") ? "landing by hand" : line_kv("what") }
    k == "" { next }
    { if (!(k in n)) o[++m] = k; n[k]++
      w = line_kv("why"); if (w == "" || w == "-") w = "no reason given"
      if (!((k SUBSEP w) in seen)) { seen[k SUBSEP w] = 1; r[k] = r[k] (r[k] == "" ? "" : "; ") w } }
    END { for (i = 1; i <= m; i++) printf "hand act: %s · %d · %s\n", o[i], n[o[i]], r[o[i]] }')" \
    || CO_HA_LINES="hand acts: not read — the run's facts could not be read"
}
# co_hand_acts_section -> `## Hand acts` and its lines, fenced; a failed read unfenced; nothing with no act
co_hand_acts_section() {
  [ "$CO_HA_READ" = yes ] || co_hand_acts
  [ -n "$CO_HA_LINES" ] || return 0
  printf '## Hand acts\n\n'
  case "$CO_HA_LINES" in
    "hand acts: not read "*) printf '%s\n' "$CO_HA_LINES" ;;
    *) printf '```\n%s\n```\n' "$CO_HA_LINES" ;;
  esac
}
# co_hand_holds_last -> the final reading; it replaces the continuation's line only when this run wrote that line.
co_hand_holds_last() {
  local was="$CO_HH_LINE" tmp
  co_hand_holds
  [ -n "$was" ] && [ "$was" != "$CO_HH_LINE" ] && [ "$CO_HH_CONT" = "$was" ] && [ -f "$CONT" ] || return 0
  bionic_need root.sh bionic_new && bionic_new "$CONT.close-out" || return 0
  tmp="$BIONIC_NEW"
  CO_WAS="$was" CO_NOW="$CO_HH_LINE" awk '
    /^## / { sec = ($0 == "## Hand-holds") }
    sec && !done && $0 == ENVIRON["CO_WAS"] { print ENVIRON["CO_NOW"]; done = 1; next }
    { print }' "$CONT" >| "$tmp" 2>/dev/null && mv -f "$tmp" "$CONT" || rm -f "$tmp"
}
# The Step 9 criteria whose test is `landing-report --hand-holds` (lib/walls.sh `matrix_close_rows`) are proved at
# total=0 by one proof event each, evidence the continuation; else pending. Never a refusal: the run is delivered.
CO_MX_LINES=""
co_matrix_settle() {  # -> CO_MX_LINES, one `matrix: <AC> <state>` line per criterion
  local acs ac
  CO_MX_LINES=""
  [ -f "${CO_LIB}/walls.sh" ] || return 0
  acs="$( bionic_need walls.sh matrix_close_rows || exit 0
          matrix_close_rows "$PLAN" )"
  for ac in $acs; do
    if ! /usr/bin/grep -qE '^hand-holds: total=0( |$)' <<< "$CO_HH_LINE"; then
      CO_MX_LINES="${CO_MX_LINES:+$CO_MX_LINES$'\n'}matrix: $ac blocked — $CO_HH_LINE"
    elif proof_event "$PLAN" "ac=$ac" "evidence=$CONT_REL"; then
      CO_MX_LINES="${CO_MX_LINES:+$CO_MX_LINES$'\n'}matrix: $ac discharged, evidence $CONT_REL"
    else
      CO_MX_LINES="${CO_MX_LINES:+$CO_MX_LINES$'\n'}matrix: $ac not written — its proof could not be appended to the run's log; the line it owes is $CO_HH_LINE"
    fi
  done
  return 0
}
# The scorecard (`landing-report --scorecard`), read before act 3 wipes the rosters it counts; only the continuation
# prints it. Unreadable, a sentence.
CO_SC_LINES=""
co_scorecard() {  # -> sets CO_SC_LINES
  local out
  out="$(cd "$ROOT" && bash "$(co_poker)" landing-report --scorecard "$PLAN" 2>/dev/null)" || out=""
  if [ -n "$out" ]; then CO_SC_LINES="$out"
  else CO_SC_LINES="scorecard: not read — session-poker.sh landing-report --scorecard $PLAN could not be read"; fi
}

# The release entry's `### The reviews` part (lib/line.sh `line_reviews_state`), when no earlier verb wrote it: `run`
# commits it on the working tip before its first act and publishes it later, the branch moved to it and a `published
# part=reviews` event naming it. Sets CO_RV_LINE (the line's words), CO_RV_COMMIT (made, unpublished), CO_RV_BASE.
CO_RV_LINE=""; CO_RV_COMMIT=""; CO_RV_BASE=""
co_reviews_prepare() {  # <check|run> -> CO_RV_LINE, and in run CO_RV_COMMIT; rc 1 when run cannot make the commit
  local mode="$1" tip tmp why
  CO_RV_LINE=""; CO_RV_COMMIT=""; CO_RV_BASE=""
  [ -n "$RELEASE" ] || { CO_RV_LINE="none — the plan names no release:"; return 0; }
  tip="$(git -C "$ROOT" rev-parse --verify -q "refs/heads/${WORKING}^{commit}" 2>/dev/null)" \
    || { CO_RV_LINE="none — $WORKING is not a branch in $ROOT"; return 0; }
  bionic_need line.sh line_reviews_state || { CO_RV_LINE="not rendered — $CO_LIB/line.sh, the renderer and the landing record's writer, cannot be loaded"; return 1; }
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/close-out-reviews.XXXXXX")" || { CO_RV_LINE="not rendered — no temporary directory"; return 1; }
  if ! line_reviews_state "$PLAN" "$ROOT" "$tip" "$WORKING" "$tmp/new"; then
    rm -rf "$tmp"; CO_RV_LINE="not rendered — $LINE_RV_SAID"; return 1
  fi
  case "$LINE_RV_STATE" in
    none) rm -rf "$tmp"; CO_RV_LINE="none — $LINE_RV_SAID"; return 0 ;;
    listed) rm -rf "$tmp"
      CO_RV_LINE="the $LINE_RV_VER entry's ### The reviews already lists the plan's $LINE_RV_N review and waiver lines"; return 0 ;;
  esac
  if [ "$mode" = check ]; then
    rm -rf "$tmp"
    CO_RV_LINE="run would render $LINE_RV_N review and waiver lines under ### The reviews of the $LINE_RV_VER entry and commit them on $WORKING @ ${tip:0:12}"
    return 0
  fi
  why="$(line_reviews_checkout "$ROOT" "$WORKING")"
  [ -z "$why" ] || { rm -rf "$tmp"; CO_RV_LINE="not rendered — $why"; return 1; }
  if line_reviews_commit "$ROOT" "$tip" "$tmp/new" \
       "close-out: the $LINE_RV_VER entry's reviews, rendered from the plan"; then
    rm -rf "$tmp"
    CO_RV_COMMIT="$LINE_RV_COMMIT"; CO_RV_BASE="$tip"
    CO_RV_LINE="$LINE_RV_N review and waiver lines rendered under ### The reviews of the $LINE_RV_VER entry, committed ${CO_RV_COMMIT:0:12} on $WORKING"
    return 0
  fi
  rm -rf "$tmp"
  CO_RV_LINE="not rendered — on $WORKING: $LINE_RV_SAID"
  return 1
}
co_reviews_publish() {  # -> the branch at CO_RV_COMMIT, its event recorded; rc 1, CO_RV_LINE saying why
  [ -n "$CO_RV_COMMIT" ] || return 0
  if ! line_reviews_move "$ROOT" "$WORKING" "$CO_RV_COMMIT" "$CO_RV_BASE" "close-out: reviews"; then
    CO_RV_LINE="not published — $WORKING could not be moved from ${CO_RV_BASE:0:12} to ${CO_RV_COMMIT:0:12}"
    return 1
  fi
  line_published_event "$PLAN" part=reviews "commit=$CO_RV_COMMIT" "branch=$WORKING" by=close-out && return 0
  CO_RV_LINE="$WORKING moved to ${CO_RV_COMMIT:0:12}, and its published event (part=reviews commit=$CO_RV_COMMIT branch=$WORKING) could not be appended to the run's log $(reader_log "$PLAN" 2>/dev/null || printf 'of %s' "$PLAN")"
  return 1
}
# What governed the run: hooks/session-start.sh's load records, read before act 3 removes them, from the run's Step 4
# (else its approval): `governed-by: <root> <commit|installed <version>> from <ISO>` per root and commit, else
# `governed-by: installed <version>`.
CO_GOV_LINES=""
co_iso_secs() {  # <text> -> its first ISO-8601 UTC instant as YYYY-MM-DDTHH:MM:SSZ, or nothing
  local iso
  iso="$(printf '%s\n' "${1:-}" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2})?Z' | head -n 1)"
  case "${#iso}" in
    17) printf '%s:00Z' "${iso%Z}" ;;
    20) printf '%s' "$iso" ;;
  esac
}
co_window_start() {  # -> the run's Step-4 instant, else its approval's, as YYYY-MM-DDTHH:MM:SSZ, or nothing
  local from
  from="$(co_iso_secs "$(co_facts step | awk -F'|' "$_READER_AWK"'line_kv("n") == "4" { print line_kv("at"); exit }')")"
  [ -n "$from" ] || from="$(co_iso_secs "$(co_facts approval | awk -F'|' "$_READER_AWK"'line_kv("key") == "step3" { print line_kv("at"); exit }')")"
  printf '%s' "$from"
}
co_governed_rows() {  # <window start|""> -> "<started>\t<root>\t<commit, or installed <version>>" per record in it
  local from="${1:-}" f l root commit started
  for f in "$TMP_DIR"/loaded-*.state; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    root=""; commit=""; started=""
    while IFS= read -r l || [ -n "$l" ]; do
      case "$l" in
        root=*) root="${l#root=}" ;;
        commit=*) commit="${l#commit=}" ;;
        started=*) started="${l#started=}" ;;
        *) break ;;
      esac
    done < "$f"
    [ -n "$root" ] && [ -n "$started" ] || continue
    if [ -n "$from" ] && [[ "$started" < "$from" ]]; then continue; fi
    [ -n "$commit" ] || commit="installed $(plugin_version "$root")"
    printf '%s\t%s\t%s\n' "$started" "$root" "$commit"
  done
  return 0
}
co_governed() {  # -> sets CO_GOV_LINES
  CO_GOV_LINES="$(co_governed_rows "$(co_window_start)" | LC_ALL=C sort \
    | awk -F'\t' '!seen[$2 FS $3]++ { printf "governed-by: %s %s from %s\n", $2, $3, $1 }')"
  [ -n "$CO_GOV_LINES" ] || CO_GOV_LINES="governed-by: installed $VERSION"
}
co_orphans() {  # <run|check> -> one `orphan:` line per live detached run under $TMP_DIR/runs
  local log out id prog
  [ -d "$TMP_DIR/runs" ] || return 0
  for log in "$TMP_DIR/runs"/*.log; do
    [ -f "$log" ] && [ -f "$log.pid" ] || continue
    [ ! -s "$log.rc" ] || continue
    id="${log##*/}"; id="${id%.log}"
    prog="$(tail -n 1 "$log.progress.tsv" 2>/dev/null | tr '\t' ' ')"
    if [ "$1" = check ]; then
      out="$(cd "$ROOT" && bash "$(co_poker)" stop-run "$log" --report-only 2>/dev/null)"
    else
      out="$(cd "$ROOT" && bash "$(co_poker)" stop-run "$log" --machine close-out --why 'an orphan at the close: no session followed it' 2>/dev/null)"
    fi
    case "$out" in
      *" — RUNNING; would TERM"*|*" — stopped ("*) say "orphan: $id — ${out#* — }; last progress: ${prog:-none}" ;;
    esac
  done
  return 0
}

# ─── Act 3: the tmp wipe
#
# Act 3 removes this session's state, dead sessions' and the unkeyed ephemera; an entry keyed to another live session
# (lib/patrol.sh's classes, lib/alive.sh's rule) is spared.
TMP_LINE=""
tmp_count() {
  find "$TMP_DIR" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l | tr -d ' '
  return 0
}

# _co_tmp_owner <basename> -> the session the entry is keyed to (after `<class>-`, to the first dot), or nothing
_co_tmp_owner() {
  local base="$1" class owner
  for class in $PATROL_STATE_CLASSES $PATROL_LOAD_CLASS; do
    case "$base" in
      "$class"-*.state|"$class"-*.state"$PATROL_STATE_ARMED_SUFFIX")
        owner="${base#"$class"-}"
        owner="${owner%%.*}"
        [ -n "$owner" ] && printf '%s\n' "$owner"
        return 0
        ;;
    esac
  done
  return 0
}

# _co_tmp_scratch <session folder> -> rc 0 with CO_SCRATCH_KEPT folders kept, an agent's still open on this session's
# roster; every other folder in it is removed, then it when empty. No other session's folder is read.
CO_SCRATCH_KEPT=0
_co_tmp_scratch() {
  local s="$1" own n
  CO_SCRATCH_KEPT=0
  own="$(roster_open_names "$(roster_path "$ROOT" "$CO_SID")" "$TMP_DIR/sweeper-$CO_SID.state" "$CO_SID")"
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    case "
$own
" in
      *"
${n##*/}
"*) if [ -d "$n" ] && [ ! -L "$n" ]; then CO_SCRATCH_KEPT=$((CO_SCRATCH_KEPT + 1)); continue; fi ;;
    esac
    rm -rf "$n"
  done <<< "$(find "$s" -mindepth 1 -maxdepth 1 2>/dev/null)"
  [ "$CO_SCRATCH_KEPT" -gt 0 ] || rmdir "$s" 2>/dev/null || :
}

# The scratch home is every project's, so only a session this project knows, by its state or its bind, is judged.
CO_SCRATCH_GONE=0
_co_scratch_dead() {
  local live="$1" sid d
  CO_SCRATCH_GONE=0
  scratch_home_ours || return 0
  while IFS= read -r sid; do
    case "$sid" in ''|*/*|.|..|"$CO_SID") continue ;; esac
    case "
$live
" in *"
$sid
"*) continue ;; esac
    d="$SCRATCH_HOME/$sid"
    [ -d "$d" ] && [ ! -L "$d" ] || continue
    rm -rf "$d" && CO_SCRATCH_GONE=$((CO_SCRATCH_GONE + 1))
  done <<< "$( { patrol_state_session_ids "$ROOT"; co_ask reader_q_sessions | sed -n 's/.*|session=\([^|]*\).*/\1/p'; } | sort -u)"
}

_co_bound_here() {
  local bound
  [ -n "$CO_SID" ] && bound="$(session_plan "$ROOT" "$CO_SID" 2>/dev/null)" && [ -n "$bound" ] || return 1
  bound="$(cd "${bound%/*}" 2>/dev/null && pwd -P)/${bound##*/}"
  [ "$bound" = "$PLAN" ]
}

# This session's engaged marker is its binding, which every plan verb asks: kept here and removed last
# (act_disengage), so a refusal later in the tail leaves the person a verb to repair by.
act_tmp() {
  local before after entry owner live_ids="" judge=yes spare_list="" removed=0 spared=0 is_spared keep="" kept=0
  before="$(tmp_count)"
  if declare -F alive_sessions >/dev/null 2>&1; then live_ids="$(patrol_live_session_ids)"; else judge=no; fi
  # The roster this reads is wiped below, so the session's scratch folder is swept first.
  scratch_home "$CO_SID"
  # Another run's session owns scratch this roster cannot judge.
  if _co_bound_here && [ -n "$SCRATCH_SESSION" ] && [ -d "$SCRATCH_SESSION" ] && scratch_home_ours; then
    _co_tmp_scratch "$SCRATCH_SESSION"
  fi
  [ "$judge" = no ] || _co_scratch_dead "$live_ids"
  if [ -n "$CO_SID" ]; then
    keep="$(engaged_marker_path "$ROOT" "$CO_SID" 2>/dev/null)" || keep=""
    [ -n "$keep" ] && [ -f "$keep" ] && [ ! -L "$keep" ] || keep=""
  fi

  if [ -d "$TMP_DIR" ]; then
    # The spare set first: the full path of every entry a live session other than this one owns.
    while IFS= read -r entry; do
      [ -n "$entry" ] || continue
      owner="$(_co_tmp_owner "${entry##*/}")"
      [ -n "$owner" ] || continue
      [ "$owner" = "$CO_SID" ] && continue
      # Membership in a newline list: both sides wrapped in newlines, so "ab" never matches "a".
      [ "$judge" = no ] || case "
$live_ids
" in
        *"
$owner
"*) ;;
        *) continue ;;   # not live — falls through to the removal pass below
      esac
      spare_list="${spare_list}${entry}
"
      spared=$((spared + 1))
    done <<< "$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 2>/dev/null)"

    while IFS= read -r entry; do
      [ -n "$entry" ] || continue
      is_spared="no"
      case "
$spare_list" in
        *"
$entry
"*) is_spared="yes" ;;
      esac
      if [ "$is_spared" != "yes" ] && [ -n "$keep" ] && [ "$entry" = "$keep" ]; then kept=1; continue; fi
      [ "$is_spared" = "yes" ] || { rm -rf "$entry"; removed=$((removed + 1)); }
    done <<< "$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 2>/dev/null)"
  fi

  after="$(tmp_count)"
  [ "$after" = "$((spared + kept))" ] || _co_refuse "$after entries remain under $TMP_DIR after the wipe ($((spared + kept)) expected, for a live neighbour's spared state and this session's engaged marker)"
  TMP_LINE="$before entries under $TMP_DIR ($removed removed, $spared spared for a live neighbour session"
  [ "$kept" -eq 0 ] || TMP_LINE="$TMP_LINE, 1 kept: this session's engaged marker, removed as close-out's last act"
  [ "$CO_SCRATCH_KEPT" -eq 0 ] || TMP_LINE="$TMP_LINE, scratch kept for $CO_SCRATCH_KEPT live folder(s) under $SCRATCH_HOME"
  [ "$CO_SCRATCH_GONE" -eq 0 ] || TMP_LINE="$TMP_LINE, the scratch of $CO_SCRATCH_GONE dead session(s) deleted under $SCRATCH_HOME"
  TMP_LINE="$TMP_LINE; this session's own state and every dead session's are never spared)"
}

# act_disengage -> the last act: this session's binding record (lib/seal.sh) and engaged marker removed; one that
# survives is a refusal.
act_disengage() {
  local m="" rec="" rc=0
  if [ -z "$CO_SID" ]; then
    say "disengaged: no session key — no engaged marker to remove"
    return 0
  fi
  seal_binding_drop "$ROOT" "$CO_SID" || rc=$?
  case "$rc" in
    0) rec=" and its binding record dropped" ;;
    2) rec="" ;;
    *) _co_refuse "the session's binding record could not be dropped (exit $rc)" ;;
  esac
  if ! m="$(engaged_marker_path "$ROOT" "$CO_SID" 2>/dev/null)"; then
    say "disengaged: no engaged marker path for this session${rec:+ —$rec}"
    return 0
  fi
  if [ ! -e "$m" ] && [ ! -L "$m" ]; then
    say "disengaged: this session holds no engaged marker — nothing to remove${rec:+;$rec}"
    return 0
  fi
  rm -f "$m" 2>/dev/null
  [ ! -e "$m" ] && [ ! -L "$m" ] || _co_refuse "the engaged marker $m survived its removal"
  say "disengaged: $m removed${rec} — close-out's last act; this session is no longer engaged"
}

# ─── Act 4: the task list
# TaskUpdate is a model tool: this act is its instruction, in the acts' line shape.
TASKS_LINE="mark every 4/*, 5–9 entry completed (TaskUpdate)"

# ─── Act 5: the continuation
#
# Every derivable field is written; the `<fill:>` marks are a person's (co_owed_line). One that exists is never
# overwritten.
CONT_LINE=""

# The standing deferrals (lib/proof.sh `proof_findings_standing`), in the form the next Step 1 card reads:
#     deferred: <record>#<n> <S> <reach> "<title>" stated="<sentence|->" from=<wave name>
co_deferrals() {  # -> the lines, or nothing
  local id s r p t owed said st
  owed="$(proof_findings_standing "$PLAN" "$ROOT" 2>/dev/null | awk '$4 == "defer"')"
  if [ -n "$owed" ]; then
    # `<record>#<n><TAB>y<sentence>` per finding, its newest from the lists
    said="$(reader_kept_read "$PLAN" lists '
      $1 == "finding" { printf "%s\ty%s\n", line_kv("ref"), line_kv("said") }')" || return 2
    while read -r id s r p t; do
      st="$(printf '%s\n' "$said" | CO_ID="$id" awk -F'\t' '$1 == ENVIRON["CO_ID"] { print $2; exit }')"
      [ -n "$st" ] || continue
      st="${st#y}"
      printf 'deferred: %s %s %s %s stated="%s" from=%s\n' "$id" "$s" "$r" "$t" "${st:--}" "$WAVE_SLUG"
    done <<< "$owed"
  fi
}

# The inherited deferrals not settled (card.sh `inherited`), carried as written. With no requirements file the path
# is `<plans dir>/<wave slug>.requirements.md`, which still says which continuation to skip.
CO_CARRIED=""
co_requirements() {  # -> the run's requirements file, or the path naming none
  local r
  r="$(plan_frontmatter_get "$PLAN" requirements)"
  case "$r" in
    '') ;;
    /*) ;;
    *)  r="$DROOT/$r" ;;
  esac
  [ -n "$r" ] && [ -f "$r" ] || r="$PLANS_DIR/$WAVE_SLUG.requirements.md"
  printf '%s\n' "$r"
}
# ─── The issues
# The issues a requirement names on its `issues:` line (card.sh `issues`) are delivered when every criterion of every
# requirement naming them is met by a passing proof or the person's approval: the criteria the requirement lists and
# those the Test design serves it with. Else each is left, with each criterion that is not and why. A delivered run
# closes its delivered issues on the host after its delivery is recorded, so a host that fails leaves the run delivered,
# undoes nothing, opens no ask and names the issue still open.
CO_ISS_DONE=""; CO_ISS_LEFT=""; CO_ISS_WHY=""
co_issues() {  # -> 0 with CO_ISS_DONE (space-joined) and CO_ISS_LEFT (`<n> (<why>)`, comma-joined); 1 when no requirement
  # names an issue; 2 when they could not be read, CO_ISS_WHY saying why
  local req named cells rc out
  CO_ISS_DONE=""; CO_ISS_LEFT=""; CO_ISS_WHY=""
  req="$(co_requirements)"
  # A file with no field pays no card's start.
  [ -f "$req" ] && /usr/bin/grep -q '^issues:' "$req" 2>/dev/null || return 1
  named="$(bash "$CO_SCRIPTS/card.sh" issues "$req" 2>&1)" || { CO_ISS_WHY="${named#card.sh: }"; return 2; }
  [ -n "$named" ] || return 1
  cells="$(co_ask reader_cells)"; rc=$?
  [ "$rc" -le 1 ] || { CO_ISS_WHY="the run's criteria could not be read through lib/reader.sh"; return 2; }
  out="$(printf 'N\n%s\nC\n%s\n' "$named" "$cells" | awk -F'\t' '
    $0 == "N" || $0 == "C" { part = $0; next }
    part == "N" && NF >= 2 { r[++nr] = $1; iss[$1] = $2; crit[$1] = $3; next }
    part == "C" && $0 != "" { split($0, f, "\037"); by[f[1]] = f[3]
      n = split(f[8], sv, /[^A-Za-z0-9.-]+/); for (i = 1; i <= n; i++) if (sv[i] != "") serves[sv[i]] = serves[sv[i]] " " f[1] }
    END {
      for (i = 1; i <= nr; i++) {
        q = r[i]; nc = split(crit[q] " " serves[q], cs, " "); why = ""; m = 0; split("", seen)
        for (j = 1; j <= nc; j++) {
          c = cs[j]; if (c == "" || (c in seen)) continue; seen[c] = 1; m++
          if (by[c] == "proof" || by[c] == "approval") continue
          why = why (why == "" ? "" : ", ") c (by[c] == "waiver" ? " waived" : " not proved")
        }
        if (!m) why = q " has no criterion"
        k = split(iss[q], is, " ")
        for (j = 1; j <= k; j++) {
          x = is[j]; if (!(x in at)) { at[x] = ++ni; num[ni] = x }
          if (why != "") left[x] = left[x] (left[x] == "" ? "" : ", ") why
        }
      }
      for (j = 1; j <= ni; j++) { x = num[j]; if (left[x] == "") print "D\t" x; else print "L\t" x "\t" left[x] }
    }')"
  CO_ISS_DONE="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "D" { printf "%s%s", (n++ ? " " : ""), $2 }')"
  CO_ISS_LEFT="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "L" { printf "%s%s (%s)", (n++ ? ", " : ""), $2, $3 }')"
  return 0
}
# co_issues_line <run|check> -> the issues line, or nothing when no requirement names one
co_issues_line() {
  local as
  co_issues; case $? in 1) return 0 ;; 2) say "issues: not read — $CO_ISS_WHY; none was closed"; return 0 ;; esac
  if [ "$1" = check ]; then
    as="$(config_value "$ROOT" host-account "" 2>/dev/null)"; [ -n "$as" ] || as="the login gh holds"
    say "issues: would close ${CO_ISS_DONE:-none}${CO_ISS_DONE:+ on the host as $as}; left ${CO_ISS_LEFT:-none}"
  else
    say "issues: delivered ${CO_ISS_DONE:-none}; left ${CO_ISS_LEFT:-none}"
  fi
}
# co_issues_close -> each delivered issue closed on the host as the project's account (lib/host.sh), with a comment
# naming the release, one line each: closed, already closed there, or still open and why
co_issues_close() {
  local n st out why="" comment
  [ -n "$CO_ISS_DONE" ] || return 0
  if ! bionic_need host.sh host_account; then why="$CO_LIB/host.sh, the host's calls, cannot be loaded"
  elif ! command -v gh >/dev/null 2>&1; then why="gh, the host's command line tool, is not on the PATH"
  elif ! host_account "$ROOT"; then why="gh gave no token for host-account: $HOST_ACCOUNT: $HOST_WHY"
  fi
  comment="Delivered in ${RELEASE:-$WAVE_SLUG}${RELEASE:+ ($WAVE_SLUG)}, closed by its close-out."
  for n in $CO_ISS_DONE; do
    if [ -z "$why" ]; then
      if st="$(cd "$ROOT" && host_gh issue view "$n" --json state --jq .state 2>&1 < /dev/null)"; then
        if [ "$st" = CLOSED ]; then say "issue $n: already closed on the host"; continue; fi
        st="$(cd "$ROOT" && host_gh issue close "$n" --comment "$comment" 2>&1 < /dev/null)" \
          && { say "issue $n: closed on the host${HOST_ACCOUNT:+ as $HOST_ACCOUNT}"; continue; }
      fi
      out="$(printf '%s' "$st" | tr '\n\r\t' '   ' | sed -E 's/ +/ /g; s/^ //; s/ $//')"
      say "issue $n: still open — ${out:-the host gave no cause}; close it by hand once the host answers"
    else
      say "issue $n: still open — $why"
    fi
  done
}

# co_inherited -> CO_REQ and CO_INHERITED, card.sh `inherited` read once; its refusal's words are the person's to read
CO_REQ=""; CO_INHERITED=""
co_inherited() {
  CO_REQ="$(co_requirements)"
  CO_INHERITED="$(bash "$CO_SCRIPTS/card.sh" inherited "$CO_REQ")"
}
co_carried() {  # -> each inherited deferred: line deferred again or open, as written, then each instruction carried
  local all
  [ -z "$CO_INHERITED" ] \
    || printf '%s\n' "$CO_INHERITED" | awk -F '\t' '$1 == "again" || $1 == "open" { print substr($0, length($1) + 2) }'
  all="$(co_ask reader_q_instructions all)" || return 1
  printf '%s\n' "$all" | awk -F'|' "$_READER_AWK"'{ i = line_kv("id"); a = line_kv("act") }
    a == "given" { w[i] = line_kv("said") } a == "lifted" { delete w[i] }
    a == "disposed" && line_kv("to") == "carried" { c[++n] = i; r[i] = line_kv("ref") }
    END { for (k = 1; k <= n; k++) if (c[k] in w) print "instruction " c[k] " — " w[c[k]] " → " r[c[k]] }'
}
# co_settled_ids -> the ids no continuation may carry forward: each inherited deferral the requirements closed or
# adopted, and each finding of this run moved fixed.
co_settled_ids() {
  local fixed
  fixed="$(_proof_moved_fixed "$PLAN" 2>/dev/null)"
  { [ -z "$CO_INHERITED" ] || printf '%s\n' "$CO_INHERITED" | awk -F'\t' '$1 == "closed" || $1 == "adopted" { split($2, f, /[ \t]+/); print f[2] }'
    [ -z "$fixed" ] || printf '%s\n' "$fixed" | awk -F'\t' '{ print $2 }'
  }
}
# co_unsettled <lines> -> the lines but blank ones and each `deferred:` line whose id is settled; $CO_SETTLED holds the ids.
co_unsettled() {
  [ -n "$1" ] || return 0
  if [ -z "$CO_SETTLED" ] && ! [[ $'\n'"$1"$'\n' =~ $'\n'[$' \t']*$'\n' ]]; then printf '%s\n' "$1"; return 0; fi
  printf '%s\n' "$1" | CO_SET="$CO_SETTLED" awk '
    BEGIN { n = split(ENVIRON["CO_SET"], s, "\n"); for (i = 1; i <= n; i++) if (s[i] != "") gone[s[i]] = 1 }
    /^deferred:[ \t]/ { split($0, f, /[ \t]+/); if (f[2] in gone) next }
    NF { print }'
}
# co_settle -> CO_SETTLED, and the deferred lines this run would write less the settled ones.
co_settle() {
  CO_SETTLED="$(co_settled_ids)"
  CO_DEFER="$(co_unsettled "$CO_DEFER")"; CO_CARRIED="$(co_unsettled "$CO_CARRIED")"
}
# co_cont_settled <ids|strip> -> the ids of the settled `deferred:` lines under the continuation's unfenced ## Deferrals;
# `strip` prints the file less those lines. Other text under the heading stays.
co_cont_settled() {
  [ -n "$CO_SETTLED" ] || [ "$1" = strip ] || return 0
  CO_SET="$CO_SETTLED" CO_ASK="$1" awk '
    BEGIN { n = split(ENVIRON["CO_SET"], s, "\n"); for (i = 1; i <= n; i++) if (s[i] != "") gone[s[i]] = 1 }
    /^[[:space:]]*```/ { fence = !fence }
    !fence && /^## / { sec = ($0 == "## Deferrals") }
    sec && !fence && /^deferred:[ \t]/ { split($0, f, /[ \t]+/); if (f[2] in gone) { if (ENVIRON["CO_ASK"] == "ids") print f[2]; next } }
    ENVIRON["CO_ASK"] == "strip" { print }' "$CONT"
}
co_cont_unsettle() {  # -> the settled lines dropped from $CONT; CO_DROPPED their ids, one a line
  local tmp
  CO_DROPPED="$(co_cont_settled ids)"
  [ -n "$CO_DROPPED" ] || return 0
  { bionic_need root.sh bionic_new && bionic_new "$CONT.close-out"; } || _co_refuse "could not drop the settled deferrals from $CONT"
  tmp="$BIONIC_NEW"
  { co_cont_settled strip >| "$tmp" && [ -s "$tmp" ] && mv "$tmp" "$CONT"; } 2>/dev/null \
    || { rm -f "$tmp"; _co_refuse "could not drop the settled deferrals from the continuation at $CONT"; }
}
co_cont_has_heading() {  # <heading> -> 0 when the existing continuation carries it outside a code fence
  CO_HEAD="$1" awk '/^[[:space:]]*```/ { fence = !fence; next } !fence && $0 == ENVIRON["CO_HEAD"] { found = 1; exit }
       END { exit !found }' "$CONT" 2>/dev/null
}
co_cont_has_deferrals() { co_cont_has_heading "## Deferrals"; }
# co_deferrals_section -> the heading, always, then this run's deferrals and what it carries
co_deferrals_section() {
  local lines="$CO_DEFER"
  [ -z "$CO_CARRIED" ] || lines="${lines:+$lines
}$CO_CARRIED"
  printf '## Deferrals\n'
  [ -z "$lines" ] || printf '\n%s\n' "$lines"
}

# An owed line not yet under the heading is added at the section's end, once.
co_cont_missing() {  # -> the owed lines not yet under ## Deferrals unfenced, in order
  CO_UNFENCED=1 co_cont_missing_under "## Deferrals" "" "$CO_DEFER${CO_CARRIED:+
$CO_CARRIED}"
}
# co_cont_write <heading> <text> lines|section -> the text added at the end of the heading's section (inside a section
# that is one fence, bar ## Deferrals), or as a new section after it; a heading the file lacks refuses.
co_cont_write() {  # <heading> <text> <lines|section> -> $CONT with the text added
  local tmp why="could not add to $1 in the continuation at $CONT"
  [ "$3" = lines ] || why="could not add a section to the continuation at $CONT"
  { bionic_need root.sh bionic_new && bionic_new "$CONT.close-out"; } || _co_refuse "$why"
  tmp="$BIONIC_NEW"
  CO_ADD="$2" CO_HEAD="$1" CO_MODE="$3" awk '
    function isfence(l) { return l ~ /^[[:space:]]*```/ }
    function fin(more,   i, f, l, nf, add) {
      add = ENVIRON["CO_ADD"]; f = 0; l = 0; nf = 0
      for (i = 1; i <= nb; i++) { if (isfence(buf[i])) nf++; if (buf[i] ~ /^[[:space:]]*$/) continue; if (!f) f = i; l = i }
      if (ENVIRON["CO_MODE"] == "section") {
        for (i = 1; i <= l; i++) print buf[i]
        print ""; print add
        for (i = l + 1; i <= nb; i++) print buf[i]
        if (more && l == nb) print ""
      } else if (!l) { print ""; print add; if (more) print "" }
      else if (ENVIRON["CO_HEAD"] != "## Deferrals" && nf == 2 && f < l && isfence(buf[f]) && isfence(buf[l])) {
        for (i = 1; i < l; i++) print buf[i]
        print add
        for (i = l; i <= nb; i++) print buf[i]
      } else {
        for (i = 1; i <= l; i++) print buf[i]
        print add
        for (i = l + 1; i <= nb; i++) print buf[i]
      }
      insec = 0; done = 1; nb = 0
    }
    /^[[:space:]]*```/ { fence = !fence }
    done { print; next }
    !insec { print; if (!fence && $0 == ENVIRON["CO_HEAD"]) insec = 1; next }
    !fence && /^## / { fin(1); print; next }
    { buf[++nb] = $0 }
    END { if (!done && insec) fin(0); if (!done) exit 3 }' "$CONT" >| "$tmp" 2>/dev/null \
    || { rm -f "$tmp"; _co_refuse "$why"; }
  [ -s "$tmp" ] || { rm -f "$tmp"; _co_refuse "$why"; }
  mv "$tmp" "$CONT" 2>/dev/null || { rm -f "$tmp"; _co_refuse "$why"; }
}
co_added_phrase() {  # <lines> -> "<n> deferred line(s)"
  local n
  n="$(printf '%s\n' "$1" | wc -l | tr -d ' ')"
  printf '%s deferred line%s' "$n" "$([ "$n" = 1 ] || echo s)"
}
co_added_ids() {  # <lines> -> the ids, space-joined
  printf '%s\n' "$1" | awk '{ printf "%s%s", (NR > 1 ? " " : ""), $2 } END { print "" }'
}

# The other sections are inserted when absent and take missing lines, none twice; any `hand-holds: ` or
# `governed-by: ` line counts, since a second close's reading must not contradict the first.
co_cont_missing_under() {  # <heading> <prefix|""> <wanted lines> -> the wanted lines the section lacks, in order;
  # CO_UNFENCED=1 counts only the section's unfenced lines as present
  CO_WANT="$3" CO_HEAD="$1" CO_PFX="$2" CO_UNF="${CO_UNFENCED:-}" awk '
    BEGIN { n = split(ENVIRON["CO_WANT"], w, "\n"); p = ENVIRON["CO_PFX"]; unf = (ENVIRON["CO_UNF"] == "1") }
    /^[[:space:]]*```/ { fence = !fence; next }
    !fence && !first && $0 == ENVIRON["CO_HEAD"] { first = insec = 1; next }
    !fence && /^## / { insec = 0; next }
    insec && !(unf && fence) { have[$0] = 1; if (p != "" && index($0, p) == 1) pfx = 1 }
    END { for (i = 1; i <= n; i++) if (w[i] != "" && !have[w[i]] && !pfx && !seen[w[i]]++) print w[i] }' "$CONT"
}
co_cont_sections() {  # <write|check> -> CO_SEC_MSG: what was or would be added; empty when nothing
  local phr="" lines miss n mode="$1"
  CO_SEC_MSG=""
  [ -n "$CO_HH_LINE" ] || co_hand_holds
  if ! co_cont_has_heading "## Hand-holds"; then
    phr="the ## Hand-holds section"
    [ "$mode" != write ] || co_cont_write "## Deferrals" "$(co_hand_holds_section)" section
  else
    miss="$(co_cont_missing_under "## Hand-holds" "hand-holds: " "$CO_HH_LINE")"
    if [ -n "$miss" ]; then
      phr="the hand-holds line under ## Hand-holds"
      [ "$mode" != write ] || co_cont_write "## Hand-holds" "$miss" lines
    fi
  fi
  lines="$(proof_inherited_lines "$PLAN" 2>/dev/null)" \
    || _co_refuse "the run's facts cannot be read, so the inherited debt it carries is not known; run close-out again"
  if [ -n "$lines" ]; then
    if ! co_cont_has_heading "## Inherited debt"; then
      phr="${phr:+$phr and }the ## Inherited debt section"
      [ "$mode" != write ] || co_cont_write "## Hand-holds" "$(co_inherited_section)" section
    else
      miss="$(co_cont_missing_under "## Inherited debt" "" "$lines")"
      if [ -n "$miss" ]; then
        n="$(printf '%s\n' "$miss" | wc -l | tr -d ' ')"
        phr="${phr:+$phr and }$n inherited line$([ "$n" = 1 ] || echo s) under ## Inherited debt"
        [ "$mode" != write ] || co_cont_write "## Inherited debt" "$miss" lines
      fi
    fi
  fi
  # Governed by goes after ## Hand-holds, so before an ## Inherited debt inserted above.
  [ -n "$CO_GOV_LINES" ] || co_governed
  if ! co_cont_has_heading "## Governed by"; then
    phr="${phr:+$phr and }the ## Governed by section"
    [ "$mode" != write ] || co_cont_write "## Hand-holds" "$(co_governed_section)" section
  else
    miss="$(co_cont_missing_under "## Governed by" "governed-by: " "$CO_GOV_LINES")"
    if [ -n "$miss" ]; then
      phr="${phr:+$phr and }the governed-by lines under ## Governed by"
      [ "$mode" != write ] || co_cont_write "## Governed by" "$miss" lines
    fi
  fi
  # Hand acts go in last after ## Hand-holds, so they stand next to it.
  [ "$CO_HA_READ" = yes ] || co_hand_acts
  if [ -n "$CO_HA_LINES" ]; then
    if ! co_cont_has_heading "## Hand acts"; then
      phr="${phr:+$phr and }the ## Hand acts section"
      [ "$mode" != write ] || co_cont_write "## Hand-holds" "$(co_hand_acts_section)" section
    else
      miss="$(co_cont_missing_under "## Hand acts" "" "$CO_HA_LINES")"
      if [ -n "$miss" ]; then
        phr="${phr:+$phr and }the hand act lines under ## Hand acts"
        [ "$mode" != write ] || co_cont_write "## Hand acts" "$miss" lines
      fi
    fi
  fi
  # The scorecard goes after ## Governed by, and is there when its heading is: a second close reads no roster.
  if ! co_cont_has_heading "## Scorecard"; then
    phr="${phr:+$phr and }the ## Scorecard section"
    [ "$mode" != write ] || { [ -n "$CO_SC_LINES" ] || co_scorecard; co_cont_write "## Governed by" "$(co_scorecard_section)" section; }
  fi
  CO_SEC_MSG="$phr"
}

# co_landings_section -> `## Landings` and `landing-report --rows <plan>`, fenced, run in a child so its `gate_ask`
# never meets this file's; unread, a sentence.
co_landings_section() {
  local out
  out="$(bash "$(plugin_root)/hooks/session-poker.sh" landing-report --rows "$PLAN" 2>/dev/null)" || out=""
  printf '## Landings\n\n'
  if [ -n "$out" ]; then
    case "$out" in
      "landings: unmeasured "*) printf '%s\n' "$out" ;;
      *) printf '```\n%s\n```\n' "$out" ;;
    esac
  else
    printf 'landings: not read — session-poker.sh landing-report --rows %s could not be read.\n' "$PLAN"
  fi
}

# co_hand_holds_section -> `## Hand-holds` and CO_HH_LINE, fenced; a failed reading is its sentence, unfenced.
co_hand_holds_section() {
  [ -n "$CO_HH_LINE" ] || co_hand_holds
  printf '## Hand-holds\n\n'
  case "$CO_HH_LINE" in
    "hand-holds: not read "*) printf '%s\n' "$CO_HH_LINE" ;;
    *) printf '```\n%s\n```\n' "$CO_HH_LINE" ;;
  esac
}

# co_scorecard_section -> `## Scorecard` and CO_SC_LINES, as the hand-holds are.
co_scorecard_section() {
  [ -n "$CO_SC_LINES" ] || co_scorecard
  printf '## Scorecard\n\n'
  case "$CO_SC_LINES" in
    "scorecard: not read "*) printf '%s\n' "$CO_SC_LINES" ;;
    *) printf '```\n%s\n```\n' "$CO_SC_LINES" ;;
  esac
}

# co_governed_section -> `## Governed by` and CO_GOV_LINES, fenced.
co_governed_section() {
  [ -n "$CO_GOV_LINES" ] || co_governed
  printf '## Governed by\n\n```\n%s\n```\n' "$CO_GOV_LINES"
}

# co_inherited_section -> `## Inherited debt` and the run's `inherited:` lines (lib/proof.sh `proof_inherited_lines`),
# fenced; nothing for a run with none.
co_inherited_section() {
  local lines
  lines="$(proof_inherited_lines "$PLAN" 2>/dev/null)" || return 2
  [ -n "$lines" ] || return 0
  printf '## Inherited debt\n\n```\n%s\n```\n' "$lines"
}

# co_task_count -> the plan's build rows not dropped; 0 with no table.
co_task_count() {
  units_rows "$PLAN" 2>/dev/null | awk -F'\t' '$3 == "build" && $10 != "dropped" { n++ } END { print n + 0 }'
}

# co_reviews_text -> `Reviews: <question> <scope> <result> (<reader>); …. ADRs: <cell>.`, each with its newest result. A
# fail the judge reads covered reads `covered — fail at <head>`.
co_reviews_text() {
  local rows adrs revs="" k res rd hd
  rows="$(co_ask reader_q_reviews | awk -F'|' "$(proof_fact_awk)"'
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION != "" {
      k = PROOF_QUESTION " " PROOF_SCOPE
      if (!(k in res)) order[++n] = k
      res[k] = PROOF_RESULT; rd[k] = PROOF_READER; hd[k] = PROOF_HEAD
    }
    END { for (i = 1; i <= n; i++) printf "%s\037%s\037%s\037%s\n", order[i], res[order[i]], rd[order[i]], hd[order[i]] }')"
  while IFS=$'\037' read -r k res rd hd; do
    [ -n "$k" ] || continue
    [ "$res" != fail ] || [ "$FACTS_RC" -ne 0 ] || res="covered — fail at ${hd:0:8}"
    revs="${revs:+$revs; }$k $res ($rd)"
  done <<< "$rows"
  adrs="$(epic_adrs_cell 2>/dev/null)"
  case "$adrs" in ''|—) adrs="none shipped" ;; esac
  printf 'Reviews: %s. ADRs: %s.' "${revs:-none recorded}" "$adrs"
}

continuation_template() {
  local sha tasks regress reviews inherited acts head resume ws line at ev whole_text
  sha="$(co_shipped_sha "$INTEGRATION")"
  acts="$(co_hand_acts_section)"
  inherited="$(co_inherited_section)" \
    || _co_refuse "the run's facts cannot be read, so the inherited debt it carries is not known; run close-out again"
  tasks="$(co_task_count)"
  # The regression: the whole pass's state at the working head (proof_whole_text), the proof's instant and log.
  if [ "$(proof_regression "$PLAN")" = no ]; then
    regress='the regression was not owed (regression: no)'
  else
    line="$(proof_last_line "$PLAN" regression)"
    if [ -z "$line" ]; then
      regress='the regression: no proof is recorded in the plan'
    else
      at="$(printf '%s\n' "$line" | sed -n 's/.* at=\([^ ]*\).*/\1/p')"
      ev="$(printf '%s\n' "$line" | sed -n 's/.* evidence=\([^ ]*\).*/\1/p')"
      whole_text="$(proof_whole_text "$PLAN" "$ROOT")"
      regress="$(printf 'the regression: whole suite %s (proved %s, %s)' "${whole_text:-unverified}" "${at:-?}" "${ev:-no record}")"
    fi
  fi
  reviews="$(co_reviews_text)"
  # A parked run's header says where the work is, and why.
  if [ "$PARKED" = yes ]; then
    ws="$(git -C "$ROOT" rev-parse --short "$WORKING" 2>/dev/null)"
    head="Parked $NOW on \`$WORKING\` @ ${ws:-?}; the merge into \`$INTEGRATION\` ($INTEGRATION at $sha) was not made: $PARKED_WHY
$tasks tasks, every one RED→GREEN; $regress."
    resume="Resume from \`$WORKING\` @ ${ws:-?}: the run is parked, and its branch and worktrees are kept. Why: $PARKED_WHY"
  else
    head="Closed $NOW. $INTEGRATION at $sha. Wave branch \`$WORKING\` $(co_into) into
\`$INTEGRATION\`: $tasks tasks, every one RED→GREEN; $regress."
    resume="Nothing to resume: the run is delivered."
  fi
  cat <<CONT_TEMPLATE
# continuation — $WAVE_SLUG${RELEASE:+ ($RELEASE)}

$head
$reviews

## Chris decides (one decision each)

1. <fill: the first decision, or "none">

## Ruled at close

- <fill: what was ruled at this close, or "none">

## Next wave: <fill: version> — \`<fill: ideas path>\`

<fill: carry-overs from this wave>

$(co_deferrals_section)

$(co_landings_section)

$(co_hand_holds_section)
${acts:+
$acts
}
$(co_governed_section)
${inherited:+
$inherited
}
$(co_scorecard_section)

## Resume instruction

$resume The epic plan (\`${EPIC_PLAN#"$DROOT"/}\`) carries this wave's row;
this file is the wave-local copy.
CONT_TEMPLATE
}

# co_owed_line -> the `<fill:>` marks left in the continuation, named, whoever wrote it.
co_owed_line() {
  local names n
  names="$(grep -o '<fill: [^>]*>' "$CONT" 2>/dev/null | sed -e 's/^<fill: //' -e 's/>$//' | awk '{ printf "%s%s", (NR > 1 ? "; " : ""), $0 } END { print "" }')"
  n="$(grep -o '<fill: [^>]*>' "$CONT" 2>/dev/null | wc -l | tr -d ' ')"
  if [ "${n:-0}" = 0 ]; then
    printf 'continuation-owed: none'
  else
    printf 'continuation-owed: %s mark%s only a person can fill — %s' "$n" "$([ "$n" = 1 ] || echo s)" "$names"
  fi
}

# CO_HH_CONT: the hand-holds line act_continuation wrote, empty when the file already held one.
CO_HH_CONT=""
co_cont_hh_none() {  # -> 0 when the continuation holds no `hand-holds: ` line under its ## Hand-holds heading
  [ -f "$CONT" ] || return 0
  ! awk '/^## / { s = ($0 == "## Hand-holds"); next } s && index($0, "hand-holds: ") == 1 { f = 1 } END { exit !f }' "$CONT"
}
# The continuation has one writer: a close row ever dispatched whose Files name it, else the close.
# co_rows_sent -> every row the log ever dispatched, cancelled or not; 2 unreadable.
co_rows_sent() {
  bionic_need reader.sh reader_kept_read || return 2
  reader_kept_read "$PLAN" state '$1 == "one" && line_kv("of") == "dispatch" { print line_kv("row") }'
}
# co_cont_owner -> the close row that owns the continuation, or nothing
co_cont_owner() {
  local rows id files e
  rows="$(units_rows "$PLAN" 2>/dev/null | CO_SENT=" $(co_rows_sent 2>/dev/null | tr '\n' ' ') " awk -F'\t' '
    $3 == "close" && $10 != "dropped" && index(ENVIRON["CO_SENT"], " " $1 " ") { print $1 "\t" $9 }')"
  while IFS=$'\t' read -r id files; do
    [ -n "$id" ] || continue
    while IFS= read -r e; do
      [ -n "$e" ] || continue
      if [ "$ROOT/$e" = "$CONT" ] || [ "$DROOT/$e" = "$CONT" ]; then printf '%s' "$id"; return 0; fi
    done <<< "$(_units_files_tokens "$files")"
  done <<< "$rows"
  return 0
}
act_continuation() {
  local hh_none=no owner
  owner="$(co_cont_owner)"
  if [ -n "$owner" ]; then
    CONT_LINE="$CONT_REL is the close row $owner's to write (its Files name it) — the close writes none of it"
    return 0
  fi
  co_cont_hh_none && hh_none=yes
  act_continuation_write
  if [ "$hh_none" = yes ] && ! co_cont_hh_none; then CO_HH_CONT="$CO_HH_LINE"; fi
}
act_continuation_write() {
  local missing
  co_heard; CO_DEFER="$(co_deferrals)" || _co_refuse "$CO_UNREAD"
  { co_inherited && CO_CARRIED="$(co_carried)"; } \
    || _co_refuse "could not read the deferrals this run inherited (card.sh inherited) — no continuation written"
  co_settle
  if [ -f "$CONT" ]; then
    # An existing continuation keeps every byte but the `deferred:` lines this run settled; owed deferrals and
    # sections are added to it.
    CONT_LINE="$CONT_REL already written — left as it stands"
    co_cont_unsettle
    [ -z "$CO_DROPPED" ] || CONT_LINE="$CONT_LINE, less $(co_added_phrase "$CO_DROPPED") this run settled"
    if ! co_cont_has_deferrals; then
      { printf '\n'; co_deferrals_section; } >> "$CONT" 2>/dev/null \
        || _co_refuse "could not append the deferrals to the continuation at $CONT"
      CONT_LINE="$CONT_LINE, with the ## Deferrals section appended"
    fi
    missing="$(co_cont_missing)"
    if [ -n "$missing" ]; then
      co_cont_write "## Deferrals" "$missing" lines
      CONT_LINE="$CONT_LINE, with $(co_added_phrase "$missing") added under ## Deferrals"
    fi
    co_cont_sections write
    [ -z "$CO_SEC_MSG" ] || CONT_LINE="$CONT_LINE; added $CO_SEC_MSG"
    return 0
  fi
  git -C "$ROOT" rev-parse --short "$INTEGRATION" >/dev/null 2>&1 \
    || _co_refuse "the integration branch '$INTEGRATION' has no commit to name in the continuation — no continuation written"
  mkdir -p "${CONT%/*}" 2>/dev/null
  continuation_template > "$CONT" 2>/dev/null
  [ -s "$CONT" ] || _co_refuse "could not write the continuation at $CONT"
  CONT_LINE="$CONT_REL written from the close-out template (every derivable field filled; the marks left are named below)"
}

# ─── Act 6: the epic's shipped-wave row
#
# The close writes no plan: it prints the wave's row, keyed on the wave number, for the orchestrator to add.

# epic_adrs_value -> the `adrs:` of the plan's spec, else the plan's own: paths joined by ` · `.
epic_adrs_value() {
  local specrel specfile adrs
  specrel="$(plan_frontmatter_get "$PLAN" "spec")"
  [ -n "$specrel" ] || specrel="$WAVE_SLUG.spec.md"
  specfile="$DROOT/$specrel"
  [ -f "$specfile" ] || specfile="$(find "$DROOT/specs" -name "${specrel##*/}" -type f 2>/dev/null | head -1)"
  [ -n "$specfile" ] && adrs="$(plan_frontmatter_get "$specfile" "adrs")" || adrs=""
  [ -n "$adrs" ] || adrs="$(plan_frontmatter_get "$PLAN" "adrs")"
  printf '%s\n' "$adrs"
}

# epic_adrs -> the ADR numbers shipped, `040, 041`: each segment's first `adr-<digits>`.
epic_adrs() {
  epic_adrs_value | awk '
    {
      n = split($0, seg, / · /)
      for (i = 1; i <= n; i++) {
        s = seg[i]; sub(/^.*\//, "", s)
        if (match(s, /adr-[0-9]+/)) printf "%s%s", (out++ ? ", " : ""), substr(s, RSTART + 4, RLENGTH - 4)
      }
    }'
}

# epic_adrs_cell -> the row's ADR cell: the numbers; `—` for `adrs: none`; the value as written for a path with no
# number. rc 1, nothing printed, when no source says: "none" and "not recorded" look alike, so the row refuses.
epic_adrs_cell() {
  local raw nums word
  raw="$(epic_adrs_value)"
  nums="$(epic_adrs)"
  if [ -n "$nums" ]; then printf '%s' "$nums"; return 0; fi
  word="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  case "$word" in
    none|"—"|-|n/a|na|n/a:*) printf '—'; return 0 ;;
    '') return 1 ;;
  esac
  printf '%s' "$raw" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's/ · /, /g' | tr -d '|\n'
  return 0
}

# epic_row_missing -> what the epic row cannot be written whole without, or nothing.
epic_row_missing() {
  if ! epic_adrs_cell >/dev/null; then
    printf 'the wave %s row of %s cannot be written whole: neither the spec nor the plan carries an adrs: line naming the ADRs this wave shipped (adr-<n> paths joined by " · ") — write "adrs: none" in the plan if it shipped none' "$WAVE_NUM" "${EPIC_PLAN##*/}"
    return 0
  fi
  if ! git -C "$ROOT" rev-parse --short "$(co_epic_branch)" >/dev/null 2>&1; then
    printf 'the wave %s row of %s cannot be written whole: the branch %s has no commit to name as the SHA' "$WAVE_NUM" "${EPIC_PLAN##*/}" "$(co_epic_branch)"
  fi
  return 0
}
# co_epic_branch -> the integration branch, or a parked run's working branch
co_epic_branch() { if [ "$PARKED" = yes ]; then printf '%s' "$WORKING"; else printf '%s' "$INTEGRATION"; fi; }
# co_shipped_sha [branch] -> the merge this close read, else <branch>'s head (the epic branch's), short.
co_shipped_sha() { git -C "$ROOT" rev-parse --short "${CO_MERGE_COMMIT:-${1:-$(co_epic_branch)}}" 2>/dev/null; }

epic_row() {
  local spec sha adrs missing
  spec="$(plan_frontmatter_get "$PLAN" "spec")"
  spec="${spec##*/}"
  [ -n "$spec" ] || spec="$WAVE_SLUG.spec.md"
  # The SHA is the merge read, else the epic branch's head; the version cell `release:` or `—`; a missing source refuses before any act.
  missing="$(epic_row_missing)"
  [ -z "$missing" ] || _co_refuse "$missing"
  sha="$(co_shipped_sha)"
  adrs="$(epic_adrs_cell)"
  # The shipped cell of a parked wave reads `parked <date>, <working branch> @ <sha>`.
  printf '| %s | %s | `%s` | `%s`, `.requirements.md` | %s | %s%s, %s @ %s |\n' \
    "$WAVE_NUM" "${RELEASE:-—}" "${PLAN##*/}" "$spec" "$adrs" "$([ "$PARKED" = yes ] && printf 'parked ')" "$TODAY" "$(co_epic_branch)" "$sha"
}

# co_epic_print -> the row, and the line that the edit is the orchestrator's, with the header a new table takes.
EPIC_SHIPPED_HEADER='| wave | version | plan | spec / requirements | ADRs | shipped |'
co_epic_print() {
  if [ ! -f "$EPIC_PLAN" ]; then
    say "shipped-row: none — no epic.plan.md beside this plan"
    return 0
  fi
  say "shipped-row: $(epic_row)"
  say "epic-edit: add the row above to the shipped table of ${EPIC_PLAN##*/} by an edit of your own; this close writes no plan (a plan with no shipped table takes the header $EPIC_SHIPPED_HEADER and its rule line first)"
}

# ─── Act 9: the step's events
#
# The steps' fields go through lib/proof.sh `proof_step_event`: at 8 what was cleaned, at 9 the delivery and then the
# archive. A value holding a `|` or a newline is refused by the writer, and the close with it.

# co_delivered_words -> step 9's `delivered=`: the minute and the run, the release, or where a parked run's work is.
co_delivered_words() {
  if [ "$PARKED" = yes ]; then
    printf 'parked on %s @ %s — %s (%s %s); the Step 8/9 tail was performed by close-out.sh without the merge act and attested against the commit gate; continuation at %s' \
      "$WORKING" "$(git -C "$ROOT" rev-parse --short "$WORKING" 2>/dev/null || printf '?')" "$PARKED_WHY" "$NOW" "$WAVE_SLUG" "$CONT_REL"
    return 0
  fi
  printf '%s %s%s — the Step 8/9 tail was performed by close-out.sh and attested against the commit gate; continuation at %s' \
    "$NOW" "$WAVE_SLUG" "${RELEASE:+ $RELEASE}" "$CONT_REL"
}

# co_close_facts -> the facts the acts will write, pending for the pre-flight (lib/proof.sh `_proof_dry_step`): step 8,
# each row's landing and each tree removed, the last two not when parked.
co_close_facts() {
  local ih id b p
  printf '8|cleanup=done|tmp-wiped=%s entries under %s (not yet wiped)|tasks-completed=%s' "$(tmp_count)" "$TMP_DIR" "$TASKS_LINE"
  [ "$PARKED" = no ] || return 0
  # A row is landed only on a merge read: with none, the judgment folds no landing, as the run would write none.
  ih="$CO_MERGE_COMMIT"
  [ -z "$ih" ] || for id in $(co_lands_rows); do printf '\npublished|row=%s|commit=%s|kind=close|by=close-out|why=merged' "$id" "$ih"; done
  co_census
  printf '%s\n' "$CO_TREES" | while IFS=$'\t' read -r id b p; do
    [ -n "$p" ] || continue
    case " $CO_WT_MERGED " in *" $b "*) printf '\ntree|row=%s|path=|branch=%s' "$id" "$b" ;; esac
  done
  return 0
}

# co_close_step8 -> step 8 with what was cleaned; a step 8 already holding its fields is an earlier close's, kept.
CO_STEP8_KEPT=no
co_close_step8() {
  local st
  st="$(co_ask reader_q_step)" || _co_refuse "$CO_UNREAD"
  case "$st" in "n=8"$'\n'*cleanup=*) CO_STEP8_KEPT=yes; return 0 ;; esac
  proof_step_event "$PLAN" 8 cleanup=done "tmp-wiped=$TMP_LINE" "tasks-completed=$TASKS_LINE" \
    || _co_refuse "what step 8 cleaned could not be appended to the run's log of $PLAN"
  st="$(co_ask reader_q_step)" || _co_refuse "$CO_UNREAD"
  case "$st" in "n=8"$'\n'*cleanup=*) ;; *) _co_refuse "step 8's fields did not land in the run's log of $PLAN" ;; esac
}

# The deploy is asked by the gate's own questions (lib/walls.sh `deploy_target_named`, `is_placeholder_value`), in a
# subshell. A target named owes all three on the delivery's step; with none named, words given for one are refused; a
# question that cannot be asked refuses.
CO_TARGET=""; CO_DEPLOY_NAMED=no; CO_DEPLOY_WHY=""; CO_DEPLOY_SAYS=""
CO_DEPLOY_FIELDS=()
co_walls_ask() {  # <lib/walls.sh function> [args] -> its exit status, asked in a subshell; 9 when it cannot be
  ( bionic_need walls.sh "$1" || exit 9
    DEPLOY_TARGET="$CO_TARGET"
    "$@" )
}
co_deploy_value() {  # <deployed|verified|monitored> -> the value given for it, or nothing
  case "$1" in deployed) printf '%s' "$CO_DEPLOYED" ;; verified) printf '%s' "$CO_VERIFIED" ;; *) printf '%s' "$CO_MONITORED" ;; esac
}
co_deploy_judge() {  # -> CO_DEPLOY_WHY, why the deploy given cannot be taken, or nothing; CO_DEPLOY_FIELDS when owed
  local k v rc miss=""
  CO_TARGET="$(plan_frontmatter_get "$PLAN" deploy_target)"
  co_walls_ask deploy_target_named; rc=$?
  case "$rc" in
    0) CO_DEPLOY_NAMED=yes ;;
    1) [ -z "$CO_DEPLOY_GIVEN" ] && return 0
       CO_DEPLOY_SAYS="deploy words given with no deploy target"
       CO_DEPLOY_WHY="the plan names no deploy target (deploy_target: ${CO_TARGET:-none}), so the words given to --${CO_DEPLOY_GIVEN// / --} have no job here: give them only for a run whose plan names the target it deployed to"
       return 0 ;;
    *) CO_DEPLOY_SAYS="the deploy question cannot be asked"
       CO_DEPLOY_WHY="the gate's deploy question (lib/walls.sh deploy_target_named) cannot be asked from $CO_LIB, so whether this run owes a deploy cannot be read"
       return 0 ;;
  esac
  for k in deployed verified monitored; do
    v="$(co_deploy_value "$k")"
    case "$v" in *[![:space:]]*) ;; *) miss="${miss:+$miss, }$k (--$k '<$(co_deploy_ask "$k")>')"; continue ;; esac
    co_walls_ask is_placeholder_value "$v"; rc=$?
    case "$rc" in
      1) CO_DEPLOY_FIELDS+=("$k=$v") ;;
      0) miss="${miss:+$miss, }$k, whose '$v' is a placeholder (--$k '<$(co_deploy_ask "$k")>')" ;;
      *) CO_DEPLOY_SAYS="the deploy question cannot be asked"
         CO_DEPLOY_WHY="the gate's placeholder ban (lib/walls.sh is_placeholder_value) cannot be asked from $CO_LIB, so the deploy's words cannot be judged"
         return 0 ;;
    esac
  done
  [ -n "$miss" ] || return 0
  CO_DEPLOY_FIELDS=()
  CO_DEPLOY_SAYS="the deploy is not answered"
  CO_DEPLOY_WHY="the plan names a deploy target (deploy_target: $CO_TARGET), and the delivery owes what was deployed, how it was verified and how it is monitored; not given: $miss"
}

# co_close_step9 -> the delivery and the deploy's three in one event, read back delivered; CO_DELIVERED_AT its instant.
CO_DELIVERED=""; CO_DELIVERED_AT=""
co_close_step9() {
  local st
  CO_DELIVERED="$(co_delivered_words)"
  proof_step_event "$PLAN" 9 "delivered=$CO_DELIVERED" ${CO_DEPLOY_FIELDS[@]+"${CO_DEPLOY_FIELDS[@]}"} \
    || _co_refuse "the delivery could not be appended to the run's log of $PLAN"
  st="$(co_ask reader_q_step)" || _co_refuse "$CO_UNREAD"
  case "$st" in *state=delivered) ;; *) _co_refuse "the delivery did not land: the run's log of $PLAN reads it open" ;; esac
  CO_DELIVERED_AT="$(co_step9_at)" || _co_refuse "$CO_UNREAD"
}

# The closed handoff, in session-poker.sh `handoff`'s shape, to its logged place, else `handoff_default_of`. A
# session's sections are kept, a missing one `- none.`, an old-shape file carried whole into them.
CO_HO_FILE=""; CO_HO_REL=""; CO_HO_WRITTEN=""; CO_HO_CLOCK=""
co_handoff_where() {  # -> sets CO_HO_FILE/REL (the pointer's path, else the default) and the instant, once
  local rel
  [ -z "$CO_HO_FILE" ] || return 0
  rel="$(co_ask reader_q_handoff 2>/dev/null | sed -n 's/^path=//p')"
  case "$rel" in '') CO_HO_FILE="$(handoff_default_of "$PLAN" "$ROOT")" ;; /*) CO_HO_FILE="$rel" ;; *) CO_HO_FILE="$ROOT/$rel" ;; esac
  CO_HO_REL="${CO_HO_FILE#"$ROOT"/}"
  CO_HO_WRITTEN="$(iso_now)"
  CO_HO_CLOCK="$(date '+%-I:%M %p')"
}
co_handoff_closed() {  # -> 0 when the handoff document's resume point is the closed one
  co_handoff_where
  [ -f "$CO_HO_FILE" ] || return 1
  case "$(handoff_line "$CO_HO_FILE" "resume point")" in 'resume point: NONE — DELIVERED at '*|'resume point: PARKED on '*) return 0 ;; esac
  return 1
}
co_handoff_write() {  # -> the closed document written, a session's sections kept; rc 1 not written
  local src=/dev/null title="" tmp old=0
  co_handoff_where
  mkdir -p "${CO_HO_FILE%/*}" 2>/dev/null || return 1
  [ ! -L "$CO_HO_FILE" ] || return 1
  if handoff_is_one "$CO_HO_FILE" link-ok; then
    title="$(sed -n '2{/^Handoff · /p;}' "$CO_HO_FILE" 2>/dev/null)"
    src="$CO_HO_FILE"
    [ -n "$title" ] || old=1
  fi
  [ -n "$title" ] || title="Handoff · ${ROOT##*/} · $(date '+%A %-I:%M %p') · $WAVE_SLUG · closed"
  bionic_need root.sh bionic_new && bionic_new "$CO_HO_FILE.close-out" || return 1
  tmp="$BIONIC_NEW"
  {
    printf 'bionic-handoff/v1\n%s\n\n' "$title"
    CO_HO_STATE="$(printf 'written: %s\ninstant: %s\nplan: %s\n%s\nworking branch: %s\ncontinuation: %s' \
        "$CO_HO_CLOCK" "$CO_HO_WRITTEN" "${PLAN#"$ROOT"/}" "$(co_resume_point)" "$(co_branch_line | sed 's/^branch: //')" \
        "$CONT_REL")" \
      awk -v secs="$HANDOFF_SECTIONS" -v old="$old" '
        BEGIN {
          n = split(secs, h, "|"); for (i = 1; i <= n; i++) H[h[i]] = 1
          # an old-shape file: its five human lines go to the section that holds their kind of thing
          M["mid-flight"] = "Open"; M["order"] = "Next"; M["rulings"] = "Decisions"; M["lessons"] = "Findings"; M["risks"] = "Open"
          # the keys the closed State writes itself: an old line under one of them is kept, marked "was"
          K["written"] = K["instant"] = K["plan"] = K["resume point"] = K["working branch"] = K["continuation"] = 1
        }
        FNR == 1 { next }
        old {
          L[++ln] = $0; next
        }
        FNR == 2 { next }
        ($0 in H) { cur = $0; next }
        $0 == "" { cur = ""; next }
        cur != "" { B[cur] = B[cur] $0 "\n" }
        END {
          if (old) {
            if (ln > 0 && L[ln] ~ /^\/bionic:canonical-sdlc /) ln--
            for (j = 1; j <= ln; j++) {
              t = L[j]
              if (t == "") continue
              if (t ~ /^ / && mode != "") {
                if (mode == "h") { sub(/^ +/, "", t); I[tgt] = I[tgt] " " t } else X = X "\n" t
                continue
              }
              key = t; mode = "m"
              if (match(t, /^[^ :][^:]*:( |$)/)) key = substr(t, 1, RLENGTH - 1); sub(/:$/, "", key)
              if (key in M) { mode = "h"; tgt = ++nh; S[nh] = M[key]; I[nh] = "- " t; continue }
              if (key in K) t = "was " t
              X = X (X == "" ? "" : "\n") t
            }
            for (j = 1; j <= nh; j++) B[S[j]] = B[S[j]] I[j] "\n"
          }
          for (i = 1; i <= n; i++) {
            if (h[i] == "Resume") break
            print h[i]
            if (h[i] == "State") { print ENVIRON["CO_HO_STATE"]; if (X != "") print X }
            else if (B[h[i]] != "") printf "%s", B[h[i]]
            else print "- none."
            print ""
          }
          print "Resume"
        }' "$src"
    printf '/bionic:canonical-sdlc %s\n' "$CO_HO_REL"
  } >| "$tmp" 2>/dev/null && mv -f "$tmp" "$CO_HO_FILE" 2>/dev/null && return 0
  rm -f "$tmp" 2>/dev/null
  return 1
}

# co_close_handoff -> the closed handoff written, its place appended to the run's log, both read back
co_close_handoff() {
  local got
  co_handoff_write || _co_refuse "the closed handoff could not be written to $CO_HO_FILE"
  co_handoff_closed || _co_refuse "the closed form did not land in the handoff file $CO_HO_FILE"
  proof_handoff_event "$PLAN" "$CO_HO_REL" || _co_refuse "the handoff's place could not be appended to the run's log of $PLAN"
  got="$(co_ask reader_q_handoff | sed -n 's/^path=//p')" || _co_refuse "$CO_UNREAD"
  [ "$got" = "$CO_HO_REL" ] || _co_refuse "the run's log does not name the handoff at $CO_HO_REL (it names ${got:-none})"
}

# ─── The gate

# gate_ask <plan-file> <sid> [<pending facts, for a dry session only>] -> GATE_RC, GATE_ERR (all of stderr), GATE_LINE
# (its refusal line) for a `git commit` judged against <plan-file>; 9 with GATE_LINE saying why when there is no gate.
# The marker binds the plan: an unbound session's verdict is exit 0. OWED_PLAN puts its waivers on this run's register.
GATE_RC=0
GATE_ERR=""
GATE_LINE=""
gate_ask() {
  local plan="$1" sid="$2" step="${3:-}" hook marker input
  GATE_RC=9; GATE_ERR=""; GATE_LINE=""
  hook="$(plugin_root)/hooks/bash-walls.sh"
  [ -f "$hook" ] || { GATE_LINE="no bash-walls.sh at $hook"; return 9; }
  marker="$(engaged_marker_path "$ROOT" "$sid")" \
    || { GATE_LINE="could not build an engagement marker path for the dry-run"; return 9; }
  mkdir -p "${marker%/*}" 2>/dev/null
  printf 'plan=%s\nengaged_at=%s\n' "$plan" "$(iso_now)" > "$marker"
  input="$(jq -n --arg s "$sid" --arg cwd "$ROOT" \
    '{session_id: $s,
      cwd: $cwd,
      hook_event_name: "PreToolUse",
      tool_name: "Bash",
      tool_input: {command: "git commit -m close-out"},
      tool_use_id: "toolu_closeout"}')"
  GATE_ERR="$(BIONIC_DRY_STEP="$step" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$sid" OWED_PLAN="$PLAN" bash "$hook" <<< "$input" 2>&1 >/dev/null)"
  GATE_RC=$?
  rm -f "$marker" "${marker%/*}/admit-$sid.state"
  GATE_LINE="$(grep -m1 '^bionic: ' <<< "$GATE_ERR")"
  [ -n "$GATE_LINE" ] || GATE_LINE="$(grep -m1 '[^[:space:]]' <<< "$GATE_ERR")"
  return 0
}

# gate_dry_run -> the attestation: the gate asked about the run as the acts left it, open at 8.
gate_dry_run() {
  { bionic_need root.sh bionic_id && bionic_id; } || _co_refuse "no id could be made for the attestation's session — the close cannot be attested"
  gate_ask "$PLAN" "closeout-${BIONIC_ID//./-}" || _co_refuse "$GATE_LINE — the close cannot be attested"
  if [ "$GATE_RC" -eq 0 ]; then
    say "gate: ok"
    return 0
  fi
  [ -n "$GATE_ERR" ] && printf '%s\n' "$GATE_ERR"
  _co_refuse "the commit gate refused the run as this close left it (rc=$GATE_RC) — its step 8 stands in the run's log and the run is open at 8; fix what the gate names and run close-out again"
}

# ─── The pre-flight: the gate's question, asked before the first act
#
# PREFLIGHT_RC: GATE_RC, or 9 with no gate; PREFLIGHT_LINE its line, PREFLIGHT_ERR its whole answer.
PREFLIGHT_RC=0
PREFLIGHT_LINE=""
PREFLIGHT_ERR=""

# co_parked_wt_line -> the worktree line of a parked plan: nothing removed, its trees named
co_parked_wt_line() {
  co_census
  printf 'none — parked, the work is kept%s' "${CO_WT_ALL:+ ($(printf '%s' "$CO_WT_ALL" | sed 's/ /, /g'))}"
}

# presence_missing -> the first thing a later act needs that the files lack, or nothing; asked before the first act.
presence_missing() {
  # A `|` in release: would split the epic row's version cell.
  case "$RELEASE" in
    *'|'*) printf 'the release: field of the plan holds a | (%s), which would split the version cell of the epic row; write the release without one' "$RELEASE"; return 0 ;;
  esac
  # The row is printed whole or the close refuses before any act; the epic plan's own table is never read.
  if [ -f "$EPIC_PLAN" ]; then
    epic_row_missing
  fi
  return 0
}

# ─── The facts the run owes
#
# The close is judged by lib/proof.sh `facts_state` at the working head, as `current 8` is. FACTS_RC (0 covered, 1 not,
# 2 undealt, 9 unasked), FACTS_HEAD, FACTS_LINES (what does not hold), FACTS_WHY, FACTS_SAYS (the hold's words).
FACTS_RC=9; FACTS_HEAD=""; FACTS_LINES=""; FACTS_WHY=""; FACTS_SAYS="the run's proofs cannot be read"
facts_judge() {
  # The close judges on a fill no older than the log (lib/proof.sh `_PROOF_FRESH`).
  local out err ah ef _PROOF_FRESH=1
  if ! declare -F facts_state >/dev/null 2>&1; then
    FACTS_WHY="the proof record (lib/proof.sh) cannot be loaded from $CO_LIB, so the facts the run owes cannot be judged"
    return 0
  fi
  # The head is `refs/heads/<branch>` (proof_branch_head), never a checkout's head or a tag of the same name.
  FACTS_HEAD="$(proof_branch_head "$PLAN" "$ROOT" 2>/dev/null)" || FACTS_HEAD=""
  if [ -z "$FACTS_HEAD" ]; then
    FACTS_WHY="the working branch $WORKING names no commit here, so the regression is uncovered and there is no head to judge the facts the run owes at"
    FACTS_SAYS="the working branch has no commit"
    return 0
  fi
  # A plan that integrates or is in the release order (units_release_asked) closes only the head the newest
  # `approved: release` names, or one only prose follows (proof_prose_past).
  if units_release_asked "$PLAN" >/dev/null 2>&1; then
    ah="$(proof_approved_head "$PLAN" release 2>/dev/null)" || ah=""
    if [ -z "$ah" ]; then
      FACTS_RC=1
      FACTS_WHY="no approved: release line names a head, so the head the user approved for release cannot be read; the user's word for the working head $FACTS_HEAD is approve release"
      ! units_order "$PLAN" >/dev/null 2>&1 || FACTS_WHY="the plan is in the release order and $FACTS_WHY"
      FACTS_SAYS="the release is not approved"
      return 0
    fi
    if [ "$ah" != "$FACTS_HEAD" ] && ! proof_prose_past "$PLAN" "$ah" "$FACTS_HEAD"; then
      FACTS_RC=1
      FACTS_WHY="the working head ${FACTS_HEAD:0:12} is not the head the user approved for release, ${ah:0:12}, and a commit past it is code or a release-set file; land only docs past the approval, or have the user approve this head (approve release)"
      FACTS_SAYS="code landed after the release approval"
      return 0
    fi
  fi
  ef=/dev/null; ! bionic_need root.sh bionic_new || ! bionic_new "$TMP_DIR/.facts-judge" || ef="$BIONIC_NEW"
  out="$(facts_state "$PLAN" "$FACTS_HEAD" 2>|"$ef")"; FACTS_RC=$?
  err=""; [ "$ef" = /dev/null ] || { err="$(cat "$ef" 2>/dev/null)"; rm -f "$ef"; }
  case "$FACTS_RC" in
    0) FACTS_WHY="" ;;
    2) FACTS_LINES="$(printf '%s\n%s' "$err" "$out" | awk 'NF')"
       FACTS_WHY="the judge could not deal this plan (facts_state exit 2), so the facts the run owes cannot be judged; what the judge said is printed with this line" ;;
    *) FACTS_RC=1
       FACTS_LINES="$(printf '%s\n' "$out" | awk -F'\t' '$NF != "covered"')"
       FACTS_WHY="the facts the run owes do not all hold at the working head $FACTS_HEAD (facts_state); record each with proof-add, or have the user waive a question"
       # A merge no whole run proved has its own exit, the person's word or the pass, named in the sentence.
       ah="$(printf '%s\n' "$FACTS_LINES" | awk -F'\t' '$1 == "regression" && $2 == "unproved" { print $4; exit }')"
       [ -z "$ah" ] || FACTS_WHY="$FACTS_WHY; the whole suite has not run at this head: $ah"
       FACTS_SAYS="$(co_facts_says "$FACTS_LINES")" ;;
  esac
  return 0
}

# co_facts_says <facts_state lines that do not hold> -> what the first holds the merge on, in a few words, and how many
# more: "the structure review failed, and 1 more". A review's piece and whole are one review.
co_facts_says() {
  printf '%s\n' "$1" | awk -F'\t' '
    NF == 0 { next }
    { st = ""; for (i = 2; i <= NF; i++) if ($i ~ /^(uncovered|owed|failing|absent|unproved)$/) { st = $i; break }
      if ($1 == "review") w = "the " $2 " review"; else if ($1 == "regression") w = "the regression"
      else if ($1 == "check") w = "the release check"; else if ($1 == "debt") w = $2; else w = "a proof the run owes"
      if (w in seen) next
      seen[w] = 1; n++
      if (n > 1) next
      if ($1 == "debt") s = w " is still red"
      else if (st == "failing") s = w " failed"
      else if (st == "owed") s = w " has red suites"
      else if (st == "unproved") s = "the merge waits on your word: the whole suite has not run at this head"
      else s = w " has not run at this head" }
    END { if (n == 0) s = "the run\047s proofs do not all hold"; else if (n > 1) s = s ", and " (n - 1) " more"; print s }'
}

# co_owed_other -> CO_OWED_WHY, the sentence naming each pending Step 9 criterion the close does not settle, or empty.
CO_OWED_WHY=""
co_owed_other() {
  local rows ac
  CO_OWED_WHY=""
  [ -f "${CO_LIB}/walls.sh" ] || return 0
  rows="$( bionic_need walls.sh matrix_close_rows || exit 0
           matrix_close_rows "$PLAN" all )"
  rows="$(printf '%s\n' "$rows" | awk -F'\t' '$2 == "other" { printf "%s%s", (n++ ? ", " : ""), $1 }')"
  [ -z "$rows" ] || CO_OWED_WHY="owed at step 9 and still unproved: $rows — prove each, or have the user waive it, then say the same close again"
}

# co_instructions -> CO_INSTRUCT_WHY, the sentence naming each standing instruction with no home, or empty: the
# close delivers no run while one stands with no disposal (lib/reader.sh `reader_q_instructions`).
CO_INSTRUCT_WHY=""
co_instructions() {
  local rows
  CO_INSTRUCT_WHY=""
  if ! rows="$(co_ask reader_q_instructions undisposed)"; then
    CO_INSTRUCT_WHY="the run's standing instructions cannot be read through lib/reader.sh"; return 0
  fi
  [ -n "$rows" ] || return 0
  rows="$(printf '%s\n' "$rows" | awk -F'|' "$_READER_AWK"'NF { printf "%s%s (\"%s\")", (n++ ? ", " : ""), line_kv("id"), line_kv("said") }')"
  [ -z "$rows" ] || CO_INSTRUCT_WHY="standing instructions with no home: $rows — give each one a home with session-poker.sh instruct dispose <id> <home>, a home its usage names, then say the same close again"
}

gate_preflight() {
  PREFLIGHT_RC=9; PREFLIGHT_LINE=""; PREFLIGHT_ERR=""
  { bionic_need root.sh bionic_id && bionic_id; } || { PREFLIGHT_LINE="no id could be made for the pre-flight's session"; return 0; }
  gate_ask "$PLAN" "closeout-preflight-${BIONIC_ID//./-}" "$(co_close_facts)"
  [ "$GATE_RC" -eq 9 ] && { PREFLIGHT_LINE="$GATE_LINE"; return 0; }
  PREFLIGHT_RC="$GATE_RC"; PREFLIGHT_LINE="$GATE_LINE"; PREFLIGHT_ERR="$GATE_ERR"
  return 0
}

# ─── Act 7: the archive
#
# archive_run prints a line a file; the archive's field is one log value, so they are joined with `; `.
ARCHIVED_LINE=""
act_archive() {
  local out rc
  out="$(archive_run "$PLAN" 2>&1)"
  rc=$?
  ARCHIVED_LINE="$(printf '%s' "$out" | tr '\n' '\036' | sed -E 's/\036$//; s/\036/; /g')"
  if [ "$rc" -ne 0 ]; then
    say "$out"
    _co_refuse "the archive step refused; the plan is closed and the refusal above is what to fix"
  fi
  return 0
}

# co_archive_preview -> archive_list's lines, the list the act reads, as the close would take them once the plan is closed
co_archive_preview() {
  local out
  out="$(archive_list "$PLAN")" || { co_would "archived: WOULD REFUSE — ${out#bionic: archive refused — }" "the archive would refuse"; return 0; }
  printf '%s\n' "$out" | archive_said "$DROOT" "archived: would move" "archived: would keep"
}

# co_lift_seal -> the run's log published to its record, then its copy dropped, between the delivery's event and the
# move: left, it would name the moved plan as gone. No home (2) is no copy; a held lock (75) refuses, since the move
# would strand the copy.
co_lift_seal() {
  local rc=0
  bionic_need log.sh log_copy_drop || rc=$?
  [ "$rc" != 0 ] || log_publish "$PLAN" \
    || _co_refuse "the run's log could not be copied to its record (exit 1); the plan is closed and was not archived, so say the same close again"
  [ "$rc" != 0 ] || log_copy_drop "$PLAN" || rc=$?
  case "$rc" in
    0|2) return 0 ;;
    75)  _co_refuse "the run's copy of its log could not be dropped: its lock was held (exit 75); the plan is closed and was not archived, so say the same close again once the holder is done" ;;
    *)   _co_refuse "the run's copy of its log could not be dropped (exit $rc); the plan is closed and was not archived" ;;
  esac
}

# co_close_archived <the run's log, found before the move> -> step 9 restated with `archived=` at the delivery's own
# second, written to that log, since the plan's new place joins none. A restated step replaces the first, deploy too.
co_close_archived() {
  local log="$1" last
  LOG_AT="$CO_DELIVERED_AT" proof_step_event "$log" 9 "delivered=$CO_DELIVERED" ${CO_DEPLOY_FIELDS[@]+"${CO_DEPLOY_FIELDS[@]}"} "archived=$ARCHIVED_LINE" \
    || _co_refuse "the archive's line could not be appended to the run's log $log"
  last="$(
    reader_events() { cat "$log"; }
    reader_q_step "$PLAN" 2>/dev/null
  )"
  case $'\n'"$last" in *$'\n'archived=*) ;; *) _co_refuse "the archive's line did not land in the run's log $log" ;; esac
}

# ─── check
#
# A diagnosis is not a failure: `check` exits 0 whatever the tail or the gate would say.
do_check() {
  local ws is verdict wt_count wt_word count missing CK_LINE CK_OWNER
  co_census
  if [ "$CURRENT" = 8 ]; then
    say "step: current: 8"
  else
    co_would "step: WOULD REFUSE — $STEP_REFUSAL"
  fi
  co_deploy_judge
  if [ -n "$CO_DEPLOY_WHY" ]; then co_would "deploy: WOULD REFUSE — $CO_DEPLOY_WHY" "$CO_DEPLOY_SAYS"
  elif [ "$CO_DEPLOY_NAMED" = yes ]; then say "deploy: deployed, verified and monitored given for $CO_TARGET; run writes them on the delivery's step"
  else say "deploy: none owed — the plan names no deploy target"; fi
  MISSING="$(presence_missing)"
  [ -z "$MISSING" ] || co_would "presence: WOULD REFUSE — $MISSING" "the epic plan's row cannot be written"
  co_owed_other
  if [ -z "$CO_OWED_WHY" ]; then say "owed: no criterion owed at step 9 is left unproved"
  else co_would "owed: WOULD REFUSE — $CO_OWED_WHY" "a criterion owed at step 9 is unproved"; fi
  co_instructions
  if [ -z "$CO_INSTRUCT_WHY" ]; then say "instructions: none stands with no home"
  else co_would "instructions: WOULD REFUSE — $CO_INSTRUCT_WHY" "a standing instruction has no home"; fi
  facts_judge
  if [ "$FACTS_RC" -eq 0 ]; then
    say "facts: every fact the run owes holds at $FACTS_HEAD"
  else
    co_would "facts: WOULD REFUSE — $FACTS_WHY" "$FACTS_SAYS"
    [ -z "$FACTS_LINES" ] || printf '%s\n' "$FACTS_LINES" | sed 's/^/  /'
  fi
  if [ "$PARKED" = yes ]; then
    verdict="parked ($PARKED_WHY)"
  else
    co_merge_read
    verdict="$(co_merge_verdict)"
  fi
  case "$verdict" in "WOULD REFUSE"*) co_would "merge: $verdict" "$(co_merge_holds)" ;; *) say "merge: $verdict" ;; esac
  is="$(git -C "$ROOT" rev-parse --short "$CO_MERGE_COMMIT" 2>/dev/null)"
  if [ "$PARKED" = yes ]; then say "tag: none — parked, no merge is tagged"
  else
    co_tag_merge check
    if [ "$TAG_RC" -eq 2 ]; then co_would "tag: WOULD REFUSE — $TAG_LINE" "the release tag cannot be made"; else say "tag: $TAG_LINE"; fi
  fi
  CO_LANDS="$(co_lands_rows)"
  if [ "$PARKED" = yes ]; then
    say "rows-landed: none — parked, no merge lands a row"
  elif [ -z "$CO_LANDS" ]; then
    say "rows-landed: none — no open integrate or close row"
  elif [ -n "$(co_lands_refusal "$CO_LANDS")" ]; then
    co_would "rows-landed: WOULD REFUSE — $(co_lands_refusal "$CO_LANDS")" "this session is not bound to the run"
  elif [ -z "$CO_MERGE_COMMIT" ]; then
    say "rows-landed: none — run lands $CO_LANDS only once the merge is seen"
  else
    local ck_open ck_id ck_land=""
    ck_open="$(co_lands_open "$CO_LANDS")"
    for ck_id in $CO_LANDS; do case " $ck_open " in *" $ck_id "*) ;; *) ck_land="$ck_land${ck_land:+ }$ck_id" ;; esac; done
    say "rows-landed: run would land $(co_lands_said "$ck_land" "$ck_open" "$CO_MERGE_REF @ ${is:-?}")"
  fi

  wt_count="$(printf '%s' "$CO_WT_ALL" | wc -w | tr -d ' ')"
  wt_word="tree"; [ "$wt_count" = 1 ] || wt_word="trees"
  if [ "$PARKED" = yes ]; then
    say "worktree-removed: $(co_parked_wt_line)"
  elif [ "$wt_count" -eq 0 ]; then
    say "worktree-removed: census: no registered trees"
  else
    say "worktree-removed: ${CO_WT_MERGED:-none} (${wt_count} registered ${wt_word})$(co_kept_said)"
  fi
  act_prune -n;     say "worktrees-pruned: run would prune $PRUNE_LINE"
  co_reviews_prepare check
  say "reviews: $CO_RV_LINE"

  co_orphans check
  co_hand_holds
  say "$CO_HH_LINE"
  co_governed
  say "$CO_GOV_LINES"
  count="$(tmp_count)"
  say "tmp-wiped: $count entries under $TMP_DIR"
  say "tasks-completed: $TASKS_LINE"
  CK_OWNER="$(co_cont_owner)"
  if [ -n "$CK_OWNER" ]; then
    say "continuation: $CONT_REL is the close row $CK_OWNER's to write (its Files name it) — run writes none of it"
  elif [ -f "$CONT" ]; then
    if ! co_cont_has_deferrals; then
      CK_LINE="continuation: $CONT_REL already written — run appends the ## Deferrals section"
    else
      { co_inherited && CO_CARRIED="$(co_carried)"; } \
        || _co_refuse "could not read the deferrals this run inherited (card.sh inherited)"
      CO_DEFER="$(co_deferrals)" || _co_refuse "$CO_UNREAD"
      co_settle
      CK_DROP="$(co_cont_settled ids)"
      missing="$(co_cont_missing)"
      if [ -n "$missing" ]; then
        CK_LINE="continuation: $CONT_REL already written — run adds $(co_added_phrase "$missing") under ## Deferrals: $(co_added_ids "$missing")"
      else
        CK_LINE="continuation: $CONT_REL already written — left as it stands"
      fi
      [ -z "$CK_DROP" ] || CK_LINE="$CK_LINE; run drops $(co_added_phrase "$CK_DROP") this run settled"
    fi
    co_cont_sections check
    say "$CK_LINE${CO_SEC_MSG:+; run also adds $CO_SEC_MSG}"
  else
    say "continuation: $CONT_REL would be written from the close-out template"
  fi
  if [ -f "$EPIC_PLAN" ] && [ -n "$(epic_row_missing)" ]; then
    co_would "shipped-row: WOULD REFUSE — $(epic_row_missing)" "the epic plan's row cannot be written"
  else
    co_epic_print
  fi
  co_handoff_where
  if [ "$PARKED" = yes ]; then
    say "handoff: would write the closed form ($(co_resume_point)) to $CO_HO_REL; the run's log would name it"
    say "archived: not asked — the run is parked, not delivered; its plan stays where it is"
  else
    say "handoff: would write the closed form (resume point NONE) to $CO_HO_REL; the run's log would name it"
    co_issues_line check
    co_archive_preview
  fi

  # The gate, asked twice, writing only synthetic markers: about the plan as it stands (at 8 usually a refusal), and
  # as `run` would write it, the pre-flight itself, so this line and `run` agree.
  { bionic_need root.sh bionic_id && bionic_id; } || { say "gate: skipped — no id could be made for the check's session"; return 0; }
  gate_ask "$PLAN" "closeout-check-${BIONIC_ID//./-}" || { say "gate: skipped — $GATE_LINE"; return 0; }
  if [ "$GATE_RC" -eq 0 ]; then
    say "gate: ok against the plan as it stands"
  else
    say "gate: would refuse the plan as it stands (rc=$GATE_RC): $GATE_LINE"
  fi
  if [ "$CURRENT" != 8 ]; then
    say "gate: not asked for the plan run would write — run stops at the step line above first"
    return 0
  fi
  gate_preflight
  if [ "$PREFLIGHT_RC" -eq 0 ]; then
    say "gate: ok against the plan run would write"
  elif [ "$PREFLIGHT_RC" -eq 9 ]; then
    co_would "gate: WOULD REFUSE before the gate is asked — $PREFLIGHT_LINE" "the commit gate would refuse the closed plan"
  else
    co_would "gate: WOULD REFUSE the plan run would write (rc=$PREFLIGHT_RC): $PREFLIGHT_LINE" "the commit gate would refuse the closed plan"
  fi
  return 0
}

# ─── run

# Test seam: hold after the wipe until `$BIONIC_CO_PAUSE_AFTER_WIPE/close.go`, 10 min at most.
co_pause_after_wipe() {
  local d="${BIONIC_CO_PAUSE_AFTER_WIPE:-}" i=0
  [ -n "$d" ] || return 0
  : > "$d/close.after-wipe"
  while [ ! -e "$d/close.go" ] && [ "$i" -lt 6000 ]; do sleep 0.1; i=$((i + 1)); done
}

do_run() {
  # Nothing is touched until each passes, in order: the step, rows out, the deploy, presence, the owed criteria, the
  # standing instructions, the session's binding, the merge, the census, the facts and the gate's pre-flight.
  [ "$CURRENT" = 8 ] || _co_refuse "$STEP_REFUSAL"
  co_rows_out
  co_deploy_judge
  [ -z "$CO_DEPLOY_WHY" ] || _co_held "$CO_DEPLOY_SAYS" "$CO_DEPLOY_WHY — nothing was done"
  MISSING="$(presence_missing)"
  [ -z "$MISSING" ] || _co_held "the epic plan's row cannot be written" "$MISSING — nothing was done"
  co_owed_other
  [ -z "$CO_OWED_WHY" ] || _co_held "a criterion owed at step 9 is unproved" "$CO_OWED_WHY — nothing was done"
  co_instructions
  [ -z "$CO_INSTRUCT_WHY" ] || _co_held "a standing instruction has no home" "$CO_INSTRUCT_WHY — nothing was done"
  # A parked plan has no landing, merge readback or census.
  CO_LANDS=""
  if [ "$PARKED" = no ]; then
    CO_LANDS="$(co_lands_rows)"
    CO_LANDS_BAD="$(co_lands_refusal "$CO_LANDS")"
    [ -z "$CO_LANDS_BAD" ] || _co_held "this session is not bound to the run" "$CO_LANDS_BAD — nothing was done"
    act_merge
  fi
  co_census
  facts_judge
  if [ "$FACTS_RC" -ne 0 ]; then
    [ -n "$FACTS_LINES" ] && printf '%s\n' "$FACTS_LINES"
    _co_held "$FACTS_SAYS" "$FACTS_WHY — nothing was done"
  fi
  gate_preflight
  [ "$PREFLIGHT_RC" -eq 9 ] && _co_held "the commit gate would refuse the closed plan" "$PREFLIGHT_LINE — nothing was done"
  if [ "$PREFLIGHT_RC" -ne 0 ]; then
    [ -n "$PREFLIGHT_ERR" ] && printf '%s\n' "$PREFLIGHT_ERR"
    _co_held "the commit gate would refuse the closed plan" \
      "the commit gate would refuse the plan this run would write (rc=$PREFLIGHT_RC) — nothing was done: no branch deleted, no tmp wiped, no continuation or epic row written"
  fi
                    say "preflight: the commit gate allows the plan this run will write"
  co_reviews_prepare run || _co_held "the release entry's reviews cannot be rendered" "$CO_RV_LINE — nothing was done"
  # Published before the merge act's readback, so it reads the branch the person merges.
  co_reviews_publish || _co_held "the release entry's reviews are not published" "$CO_RV_LINE"
                    say "reviews: $CO_RV_LINE"
  if [ "$PARKED" = yes ]; then
    MERGE_LINE="$(co_parked_merge_line)"; say "merge: $MERGE_LINE"
    LANDS_LINE="none — parked, no merge lands a row"; say "rows-landed: $LANDS_LINE"
    WT_LINE="$(co_parked_wt_line)"; say "worktree-removed: $WT_LINE"
  else
    act_merge;      say "merge: $MERGE_LINE"
    co_tag_merge run; say "tag: $TAG_LINE"
    act_lands "$CO_LANDS"; say "rows-landed: $LANDS_LINE"
    act_worktrees;  say "worktree-removed: $WT_LINE"
    co_host_branch; say "host-branch: $HOST_LINE"
  fi
  co_orphans run
  co_governed;      say "$CO_GOV_LINES"
  # Read before act_tmp wipes the rosters it counts: the continuation's `## Scorecard` prints this reading.
  co_scorecard
  act_tmp;          say "tmp-wiped: $TMP_LINE"
  act_prune;        say "worktrees-pruned: $PRUNE_LINE"
  co_pause_after_wipe
                    say "tasks-completed: $TASKS_LINE"
  # NOW again: `delivered:` ends the hand-holds window, so every act above falls in or before its minute.
  NOW="$(date -u +%Y-%m-%dT%H:%MZ)"
  act_continuation; say "continuation: $CONT_LINE"
  [ -z "$CO_LANDS_OPEN" ] || { act_lands "$CO_LANDS_OPEN" after; say "rows-landed: $LANDS_LINE"; }
                    say "$(co_owed_line)"
  co_epic_print
  # Step 8, then the attestation while the run is open at 8, then step 9; a refusal leaves step 8 and no delivery.
  co_close_step8
  if [ "$CO_STEP8_KEPT" = yes ]; then say "step8: the step 8 standing in the run's log is kept, attested-by close-out.sh $VERSION"
  else                say "step8: CLOSED $NOW, attested-by close-out.sh $VERSION"; fi
  gate_dry_run
  co_close_step9
  co_close_handoff
  co_hand_holds_last; say "$CO_HH_LINE"
  co_matrix_settle; [ -z "$CO_MX_LINES" ] || say "$CO_MX_LINES"
  co_hold_release
  if [ "$PARKED" = yes ]; then
    # Not archived, no notice: the resume reads the plan where it is.
                    say "handoff: the closed form ($(co_resume_point)) written to $CO_HO_REL; the run's log names it"
                    say "step9: delivered: parked on $WORKING @ $(git -C "$ROOT" rev-parse --short "$WORKING" 2>/dev/null) — $PARKED_WHY"
                    say "archived: not asked — the run is parked, not delivered; its plan stays where it is"
  else
                    say "handoff: the closed form (resume point NONE) written to $CO_HO_REL; the run's log names it"
                    say "step9: delivered: $NOW $WAVE_SLUG${RELEASE:+ $RELEASE}"
    co_issues_line run
    co_issues_close
    co_archive_tail
    co_deliver_notice
  fi
  act_disengage
}

# co_archive_tail -> the run moved, step 9 restated with its line; an abandoned run has no step 9 to restate
co_archive_tail() {
  CO_LOG="$(reader_log "$PLAN" 2>/dev/null)" || _co_refuse "the run's log of $PLAN cannot be found, so the archive's line has nowhere to go; nothing was moved"
  co_lift_seal
  act_archive
  [ "$CO_STATE" = abandoned ] || co_close_archived "$CO_LOG"
  say "archived: $ARCHIVED_LINE"
}
co_archive_finish() {
  local l
  CO_DELIVERED="$(printf '%s\n' "$CO_STEP" | sed -n 's/^delivered=//p')"
  while IFS= read -r l; do
    case "$l" in deployed=*|verified=*|monitored=*) CO_DEPLOY_FIELDS+=("$l") ;; esac
  done <<< "$CO_STEP"
  CO_DELIVERED_AT="$(co_step9_at)" || _co_refuse "$CO_UNREAD"
  co_archive_tail
}

# co_deliver_notice -> one `delivered:<run>` item opened, sent and closed on this session's ledger when a channel is
# declared: news, not a need. Silent and never fatal; a second `run` never reaches here.
co_deliver_notice() {
  local key
  declare -F owed_open >/dev/null 2>&1 || return 0
  declare -F notify_declared >/dev/null 2>&1 || return 0
  notify_declared || return 0
  key="delivered:$(printf '%s' "$WAVE_SLUG" | tr -c 'A-Za-z0-9._-' '-')"
  OWED_ROOT="$ROOT" OWED_SID="$CO_SID" owed_open --answers - "$key" "delivered: $WAVE_SLUG" \
    "close-out: step9: delivered: $NOW $WAVE_SLUG${RELEASE:+ $RELEASE}" >/dev/null 2>&1 || return 0
  OWED_ROOT="$ROOT" OWED_SID="$CO_SID" owed_send delivered: >/dev/null 2>&1
  OWED_ROOT="$ROOT" OWED_SID="$CO_SID" owed_close "$key" delivered >/dev/null 2>&1
  return 0
}

case "$VERB" in
  run)   case "$CO_STATE" in delivered) co_archive_finish ;; abandoned) co_archive_tail ;; *) do_run ;; esac ;;
  check) do_check; [ -z "$CO_HOLD_WHY" ] || co_hold "${CO_HOLD_SAYS:-close-out stopped}" "close-out check: $CO_HOLD_WHY" ;;
esac
exit 0
