# shellcheck shell=bash
# hooks/poker/judge.sh — the judge and the verbs that ask it (current, judge, cover). A part of
# hooks/session-poker.sh, which sets every global and loads it; defines functions only.

# cur8_owed_waivers settles the ledger (lib/owed.sh): a `failing` review line opens `waive:<question>` (the waive
# verb closes it), any other question's item closes. With the unruled AC ids, it opens `row:<AC>` for each (the release
# approval card settles it) and closes every other `row:` item; without them the row items stay. Opening is idempotent
# per key. Prints nothing; never changes the verdict.
cur8_owed_waivers() {  # <facts_state output> [<unruled AC ids, one per line>] -> always 0; the no-channel line on stderr when it opened one
  local q fl k o=""
  declare -F owed_open >/dev/null 2>&1 || return 0
  for q in $PROOF_QUESTIONS; do
    fl="$(printf '%s\n' "$1" | awk -F'\t' -v q="$q" '$1 == "review" && $2 == q && $(NF - 1) == "failing" { print; exit }')"
    if [ -n "$fl" ]; then
      OWED_ROOT="$PV_REPO" owed_open "waive:$q" "waiver: $q" "$fl" >/dev/null 2>&1 && o=yes
    else
      poker_owed_close "$PV_REPO" "waive:$q" "no longer failing"
    fi
  done
  [ "$#" -ge 2 ] || return 0
  for k in $2; do
    OWED_ROOT="$PV_REPO" owed_open "row:$k" "ruling: row $k" "$(cur8_unruled_line "$k")" >/dev/null 2>&1 && o=yes
  done
  while IFS= read -r k; do
    case "$k" in row:?*) : ;; *) continue ;; esac
    /usr/bin/grep -qxF "${k#row:}" <<< "$2" || poker_owed_close "$PV_REPO" "$k" "ruled"
  done <<OWED_ROWS
$(OWED_ROOT="$PV_REPO" owed_list 2>/dev/null | cut -f1)
OWED_ROWS
  [ -z "$o" ] || owed_unheard >&2 || :
  return 0
}

# cur8_unruled [awaiting] -> the AC id of each criterion the advance to 8 finds unruled, one per line, by the commit
# gate's own walls.sh `matrix_unruled` in a subshell, so the advance and every later commit answer a row one way. With
# `awaiting`, only the ids that await their person. rc 1 with no library, 2 when the run's facts cannot be read.
cur8_unruled() {
  [ -f "$BIONIC_LIB/walls.sh" ] || return 1
  ( . "$BIONIC_LIB/walls.sh" >/dev/null 2>&1 || exit 1
    declare -F matrix_unruled >/dev/null 2>&1 || exit 1
    matrix_unruled "$PV_PLAN" 8 "${PV_HEAD8:-}" "$@" )
}

# cur8_awaiting_line -> the printf format of the line for an unruled row awaiting its person, %s the criterion. The
# release approval card (card.sh `_card_settles`) reads this function from this file to settle it by these words.
cur8_awaiting_line() {
  printf '%s' "bionic: commit refused — %s awaits its person's confirmation (it is proved; its person confirms it at release: reply <n> confirm, <n> being the decision the release approval card gives it)"
}

# cur8_unruled_line <AC> -> the refusal's line for an unruled row: `cur8_awaiting_line` for an id in PV_AWAIT8, else
# the matrix arm's own fact.
cur8_unruled_line() {
  local fmt
  case $'\n'"${PV_AWAIT8:-}"$'\n' in
    *$'\n'"$1"$'\n'*)
      fmt="$(cur8_awaiting_line)"
      # shellcheck disable=SC2059  # the format is cur8_awaiting_line, whose only conversion is its one %s
      printf "$fmt" "$1"
      return 0 ;;
  esac
  printf 'bionic: commit refused — the auditor has not confirmed %s (rule it: the auditor confirms it, the row is waived, or a T4 row carries its user'"'"'s confirmation)' "$1"
}

# cover_basis <plan> <question> <a> <b> -> lib/proof.sh `facts_cover`'s lines for that range and question, with its rc;
# rc 2 with no library. The one call, shared by `cur7_judge` and the `cover` verb so both say one thing of a range.
# Only a person's ask reaches it: never the tick or a wall.
cover_basis() {
  if ! bionic_need proof.sh facts_cover; then
    printf 'cover: the proof record (lib/proof.sh) cannot be loaded from %s\n' "$BIONIC_LIB" >&2
    return 2
  fi
  facts_cover "$1" "$3" "$4" "$2"
}

# cur8_unapproved_line -> the printf format of `current 8`'s refusal with no release approval; its three %s are the
# order clause (empty with no release row), what is missing, and the working head. card.sh `_card_settles` reads this
# function from this file, so a rewording changes both. A percent sign in it is written as two.
cur8_unapproved_line() {
  printf '%s' "REFUSED — current: 8%s is admitted at the head the user approved for release, and %s; the user's word for the working head %s is approve release '<reply>'. The plan is unchanged."
}

# cur8_stale_line -> the printf format of `current 8`'s refusal when code or a release-set file landed past the approved
# head; its two %s are the working head and the approved one. Read by the card as `cur8_unapproved_line` is.
cur8_stale_line() {
  printf '%s' "REFUSED — current: 8 is admitted at the head the user approved for release: the working head %s is not the head the user approved for release, %s, and a commit past it is code or a release-set file. Land only docs past the approval, or have the user approve this head (approve release '<reply>'). The plan is unchanged."
}

# cur8_release_holds <approved head> <working head> -> 0 when the approval covers the working head: the same head, or
# only prose touching no release-set file past it (`proof_prose_past`). The one staleness test: the advance refuses on
# it and the card asks the approval again on it.
cur8_release_holds() { [ "$1" = "$2" ] || proof_prose_past "$PV_PLAN" "$1" "$2"; }

# cur8_approved_head -> returns when the newest `approved: release` head holds for PV_HEAD8; otherwise refuses
# `current 8`, exit 1, naming both heads.
cur8_approved_head() {
  local ah fmt missing order=""
  ah="$(proof_approved_head "$PV_PLAN" release 2>/dev/null)" || ah=""
  [ -z "$PV_ORDER" ] || order=" in the order (the regression row $PV_ORDER before review and the release)"
  if [ -z "$ah" ]; then
    missing="$PV_PLAN carries no approved: release line"
    ! proof_approved "$PV_PLAN" release || missing="the newest approved: release line names no head"
    fmt="$(cur8_unapproved_line)"
    # shellcheck disable=SC2059  # the format is cur8_unapproved_line, whose only conversions are its three %s
    die "$(printf "$fmt" "$order" "$missing" "$PV_HEAD8")"
    exit 1
  fi
  if ! cur8_release_holds "$ah" "$PV_HEAD8"; then
    fmt="$(cur8_stale_line)"
    # shellcheck disable=SC2059  # the format is cur8_stale_line, whose only conversions are its two %s
    die "$(printf "$fmt" "${PV_HEAD8:0:12}" "${ah:0:12}")"
    exit 1
  fi
}

# cur7_judge <7|8> -> returns when lib/proof.sh `facts_state` says every fact the plan owes holds at the working
# branch's ref (`proof_branch_head`, never a checkout's head), set in PV_HEAD8; otherwise refuses `current <step>`,
# exit 1, printing each owed line that does not hold. At 8 every matrix row must be ruled, and a plan that integrates
# (`units_release_asked`) also needs the release approval to hold at that head.
# It judges on the run's log, never the kept facts the tick reads (`_PROOF_FRESH`).
cur7_judge() {
  local step="$1" wb out rc err _PROOF_FRESH=1
  if ! bionic_need proof.sh facts_state; then
    die "REFUSED — current: $step is admitted on the facts the run owes, and the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; the plan is unchanged."
    exit 2
  fi
  wb="$(plan_working_branch "$PV_PLAN")"
  if [ -z "$wb" ]; then
    die "REFUSED — current: $step is admitted on the facts the run owes at the working head, and the plan names no working-branch:, so the regression is uncovered; add 'working-branch: <branch>' to the plan's header; the plan is unchanged."
    exit 1
  fi
  PV_HEAD8="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || PV_HEAD8=""
  case "$PV_HEAD8" in
    [0-9a-f]*) : ;;
    *)
      die "REFUSED — current: $step is admitted on the facts the run owes at the working head, and the working branch $wb names no commit here, so the regression is uncovered (there is no head to judge); the plan is unchanged."
      exit 1 ;;
  esac
  PV_ORDER="$(units_order "$PV_PLAN" 2>/dev/null)" || PV_ORDER=""
  PV_INTEG=""; ! units_release_asked "$PV_PLAN" 2>/dev/null || PV_INTEG=yes
  local unruled="" ac
  if [ "$step" = 8 ] && ! unruled="$(cur8_unruled)"; then
    die "REFUSED — current: 8 is admitted only when every matrix row is ruled, and the matrix check (walls.sh matrix_unruled) cannot be loaded from $BIONIC_LIB or the run's facts could not be read; the plan is unchanged."
    exit 2
  fi
  # A row awaiting its person is unruled at any rigor: the commit gate asks its confirmation from 8.
  PV_AWAIT8=""
  [ "$step" != 8 ] || PV_AWAIT8="$(cur8_unruled awaiting 2>/dev/null)" || PV_AWAIT8=""
  unruled="$(printf '%s\n%s\n' "$unruled" "$PV_AWAIT8" | awk 'NF && !s[$0]++')"
  out="$(facts_state "$PV_PLAN" "$PV_HEAD8" 2>"$PV_NEW.judge")"; rc=$?
  err="$(cat "$PV_NEW.judge" 2>/dev/null)"; rm -f "$PV_NEW.judge"
  # Under `--check` the ledger functions do nothing, so the check prints the advance's words and writes no ledger.
  if [ "$rc" -ne 2 ]; then
    ( [ -z "${PV_CHECK:-}" ] || { owed_open() { :; }; owed_list() { :; }; poker_owed_close() { :; }; }
      if [ "$step" = 8 ]; then cur8_owed_waivers "$out" "$unruled"; else cur8_owed_waivers "$out"; fi )
  fi
  # The approval is asked last: asked first, its refusal would hide the other facts from the release card.
  if [ "$rc" -eq 0 ] && [ -z "$unruled" ]; then
    [ "$step" != 8 ] || [ -z "$PV_INTEG" ] || cur8_approved_head
    return 0
  fi
  for ac in $unruled; do printf '%s\n' "$(cur8_unruled_line "$ac")" >&2; done
  if [ "$rc" -eq 0 ]; then
    die "current: 8 waits on a ruling of each row above; settle each on the release approval card, or waive it with waive <AC> '<their words>'. The plan is unchanged."
    exit 1
  fi
  if [ "$rc" -eq 2 ]; then
    die "REFUSED — current: $step is admitted on the facts the run owes, and the judge could not deal this plan (facts_state exit 2); the plan is unchanged. The judge said:"
    [ -z "$err" ] || printf '%s\n' "$err" >&2
    [ -z "$out" ] || printf '%s\n' "$out" >&2
    exit 1
  fi
  # facts_state knows no step: its unproved regression line names the release card's reply, which at 7 cannot exist yet.
  if [ "$step" = 7 ]; then
    out="$(printf '%s\n' "$out" | awk -F'\t' -v OFS='\t' -v x="$(proof_unproved_needs "$PV_PLAN" "$PV_REPO" "$PV_HEAD8" 7)" \
      '$1 == "regression" && $2 == "unproved" && NF == 4 { $4 = x } { print }')"
  fi
  die "REFUSED — current: $step is admitted only when every fact the run owes holds at the working head $PV_HEAD8, and these do not (facts_state):"
  # Under each `review <q> … uncovered <a>..<b>` line go the `cover <sha> <basis>` lines that say why.
  local cv_line cv_k cv_q cv_rest cv_st cv_rng
  while IFS= read -r cv_line; do
    [ -n "$cv_line" ] || continue
    IFS='	' read -r cv_k cv_q cv_rest cv_rest cv_st cv_rng <<COVER_LINE
$cv_line
COVER_LINE
    case "$cv_k:$cv_st:$cv_rng" in
      review:uncovered:?*..?*)
        printf '%s\n' "$cv_line" >&2
        cover_basis "$PV_PLAN" "$cv_q" "${cv_rng%%..*}" "${cv_rng##*..}" >&2 || : ;;
      *) printf '%s\n' "$cv_line" >&2 ;;
    esac
  done <<COVER_JUDGED
$(printf '%s\n' "$out" | awk -F'\t' '$NF != "covered"')
COVER_JUDGED
  die "Take the review or the regression run each line names and record it with proof-add, or have the user waive a question with waive <question> '<reply>'; the plan is unchanged. A red suite of the whole run is a fix row's: its own suites plus the red one."
  exit 1
}

# current_admit -> everything `current <N>` asks before it appends, shared with `--check` so the two answer alike:
# the commit gate with the step pending (`plan_verb_dry`), then the facts judge at 7; at 8 the judge alone, since what
# the gate asks at 8 is the close's. Sets PV_HOW; exits on every refusal in the advance's words and code.
current_admit() {
  PV_HOW="judged at that step first"
  case "$PV_KEY" in
    8|8a|8b) ;;
    *) [ "$PV_CUR" != "$PV_KEY" ] || return 0 ;;
  esac
  case "$PV_KEY" in
    7)
      plan_verb_dry current "current: $PV_KEY" "$PV_KEY"
      cur7_judge 7
      PV_HOW="judged at that step first; every fact the run owes holds at $PV_HEAD8 (facts_state)" ;;
    8|8a|8b)
      cur7_judge 8
      PV_HOW="every fact the run owes holds at $PV_HEAD8 (facts_state)"
      [ -z "$PV_INTEG" ] || PV_HOW="$PV_HOW, the head the user approved for release" ;;
    *) plan_verb_dry current "current: $PV_KEY" "$PV_KEY" ;;
  esac
}

# advance_judge <step> -> runs current_admit in a subshell and prints `current <N> --check: would advance` on stdout
# or `… would refuse` on stderr, then that path's lines on the same stream; rc is the advance's (1: would refuse).
# Appends nothing. Reads PV_* as `plan_verb_open` set them.
advance_judge() {
  local out rc PV_KEY="$1" PV_CHECK=1
  out="$(current_admit 2>&1)"; rc=$?
  if [ "$rc" -eq 0 ]; then
    say "current $PV_KEY --check: would advance"
    [ -z "$out" ] || printf '%s\n' "$out"
    [ "$PV_CUR" != "$PV_KEY" ] || say "current — the run already stands at step $PV_KEY; the advance would append nothing."
  else
    die "current $PV_KEY --check: would refuse"
    [ -z "$out" ] || printf '%s\n' "$out" >&2
  fi
  return "$rc"
}

  # current <N> [--check]: admits (current_admit), then appends the step to the run's log (`proof_step_event`); the
  # plan's bytes never change. Step 9 is close-out's. `--check` prints advance_judge's answer and exits 0 on either
  # verdict (lib/refuse.sh `refuse_ordinary_exit`).
  poker_verb_current() {
    case "$PV_KEY" in
      9|9a|9b)
        die "REFUSED — step 9 is close-out's to take, with its delivery (bash <plugin-root>/scripts/close-out.sh); nothing was appended."
        exit 1 ;;
    esac
    ! declare -F git_hold >/dev/null 2>&1 || git_hold "$(_bionic_root_abs "$PWD")" || :
    plan_verb_open current
    if [ -n "${PV_CUR_UNREAD:-}" ]; then
      die "REFUSED — the step of $PV_PLAN could not be read (the run's facts did not fold), so the advance is judged from no step; nothing was appended. run again: session-poker.sh current $PV_KEY, once the fold's own line above is mended."
      exit 2
    fi
    if [ -n "$PV_CHECK" ]; then
      local rc
      advance_judge "$PV_KEY"; rc=$?
      exit "$(refuse_ordinary_exit check "$rc")"
    fi
    current_admit
    if [ "$PV_CUR" = "$PV_KEY" ]; then
      say "current — the run already stands at step $PV_KEY; nothing was appended."
      exit 0
    fi
    if ! proof_step_event "$PV_PLAN" "$PV_KEY"; then
      die "REFUSED — step $PV_KEY could not be appended to the run's log of $PV_PLAN; nothing was appended."
      exit 2
    fi
    say "current — step $PV_KEY appended to the run's log (was ${PV_CUR:-none}); $PV_PLAN is unchanged; $PV_HOW."
    exit 0
  }

  # judge_gate_hold <step>... -> sets _WG_HELD to one gate pass (walls.sh `wall_gate_judge_steps`) over the steps the
  # gate would be asked about, when two or more are, so each step's `plan_verb_dry` reads it. Otherwise nothing is held.
  # Never exported, so no environment hands the gate an answer.
  judge_gate_hold() {
    local n steps=""
    unset _WG_HELD
    for n in "$@"; do
      case "$n" in 8|8a|8b) continue ;; esac
      [ "$PV_CUR" != "$n" ] || continue
      case " $steps " in *" $n "*) continue ;; esac
      steps="$steps $n"
    done
    # shellcheck disable=SC2086  # the steps are words the case above kept, split on purpose
    set -- $steps
    [ "$#" -ge 2 ] || return 0
    [ -f "$BIONIC_LIB/walls.sh" ] && [ -n "$PV_MARK" ] && command -v jq >/dev/null 2>&1 || return 0
    mkdir -p "${PV_MARK%/*}" 2>/dev/null
    printf 'plan=%s\nengaged_at=%s\n' "$PV_PLAN" "$(iso_now)" > "$PV_MARK"
    _WG_HELD="$( for _pv_l in context.sh git-argv.sh refuse.sh root.sh run.sh session.sh units.sh fold.sh walls.sh; do
                   # shellcheck source=/dev/null
                   . "$BIONIC_LIB/$_pv_l" >/dev/null 2>&1 || exit 2
                 done
                 wall_gate_judge_steps "$PV_REPO" "$PV_SID" "git commit -m current" "$@" 2>/dev/null )" || _WG_HELD=""
    rm -f "$PV_MARK"
  }

  # judge <N>… : advance_judge for each step in one process, each answer closed by `judged <N> exit <rc>` on stdout.
  # Appends nothing; exits on the highest rc through `refuse_ordinary_exit` (a would-refuse 1 exits 0, a 2 stays).
  poker_verb_judge() {
    local n rc worst=0
    plan_verb_open current
    if [ -n "${PV_CUR_UNREAD:-}" ]; then
      die "REFUSED — the step of $PV_PLAN could not be read (the run's facts did not fold), so the advance is judged from no step; nothing was appended. run again: session-poker.sh current $PV_KEY, once the fold's own line above is mended."
      exit 2
    fi
    # The fold is taken once here, so every step's subshell inherits it.
    ! declare -F _proof_facts >/dev/null 2>&1 || _proof_facts "$PV_PLAN" >/dev/null 2>&1 || :
    judge_gate_hold "$@"
    for n in "$@"; do
      advance_judge "$n"; rc=$?
      say "judged $n exit $rc"
      [ "$rc" -le "$worst" ] || worst="$rc"
    done
    exit "$(refuse_ordinary_exit judge "$worst")"
  }

