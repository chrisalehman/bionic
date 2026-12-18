#!/bin/bash
# payload/scripts/lib/line.sh — the landing line: a row's commit merged onto a base in a landing tree (a candidate),
# published by a fast-forward of the working branch under one lock; its state is a fold over the run's log.
#
# THE RECORD: one `log_append` per line; a value holding `|` or a line break is refused. Events and fields:
#   ready     row name commit branch tree suites debt sid [until] [carrier=<pid>:<start>, a hand landing's]
#   candidate row base commit tree suites [cause [paths | suite]]   (cause: first, ready, shared paths, standing suite,
#             declared suite, base, moved, conflict paths; `_line_cause_put`. A line with no cause is older and reads
#             as before.)
#   verdict   row commit suite result log admitted [asked behind] width [tree probe reused carried starts]   (`_line_verdict_put`)
#   check     state row [commit] [why] [on req]
#   standing  head suite lines log cause against   (`_line_cause`)
#   returned  row why detail log
#   stalled   row logs
#   published row commit kind by why [numbers] ... suites [command command-log]   (kind: queue | hand | git; numbers:
#             `_line_numbers`; command: the declared command's exit, `_line_command`)
#   stop-run, integrate, close-out: acts no fold reads
#
# THE FOLD. `line_state` prints one tab-separated line per open entry:
#   <row> <name> <commit> <present yes|no> <base> <candidate> <outcome> <suites>
# A `ready` opens or replaces the row's entry; a `published` or `returned` closes it. Present: carrier `-` (the
# row's check) or a live carrier; `none` never. The base: the accepted head (`-` when none). Outcome: stalled (after its candidate and latest ready), waiting (no
# candidate), green, declared (every red the declared debt), standing (every red one a `standing` names at its
# base), else proving.
#
# A plain git merge is counted (`_line_count_git`): `published kind=git` per open entry and plan-row tree whose own commit
# the head brought, when no `published` names the head and no live holder has the publish lock, whose publish it would count twice.
#
# bash 3.2: no associative arrays, no BASHPID.

_LINE_LIB_DIR="$( cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P )"
# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# Soft: a copy of this file read away from its directory finds no time.sh and still loads.
bionic_need time.sh _time_epoch || :
bionic_need worktree.sh _wt_proofs_put
bionic_need slots.sh _slots_take_one
bionic_need suite.sh bionic_suite_start

# The caller of `line_publish` names itself: the queue by default; the hand landing sets kind=hand, by, why and LINE_SID.
LINE_KIND="queue"; LINE_BY="-"; LINE_WHY="-"; LINE_SID=""; LINE_MARKED=""; LINE_PUBLISHED_SUITES=none; LINE_NOTE=()
LINE_PROMISED=-; LINE_ACTUAL=-   # the last run's promised and actual seconds

# The limit a suite's landing run is shown slow past, in seconds; it refuses nothing.
LINE_SUITE_BAR="${BIONIC_LINE_SUITE_BAR:-600}"
case "$LINE_SUITE_BAR" in ''|*[!0-9]*) LINE_SUITE_BAR=600 ;; esac
# The landing bar, minutes ready→landed, read only through session-poker.sh `sitrep_bar`.
LINE_LANDING_BAR=15

_line_now() { iso_now; }
_line_me() {  # sets LINE_ME to `<pid>:<start>` of the calling (sub)shell; never call it inside `$( )`
  local p=""   # this (sub)shell's own pid, which `$$` is not
  ! bionic_need root.sh bionic_id || ! bionic_id || p="${BIONIC_ID%%.*}"
  LINE_ME="${p}:$(_slots_since "$p")"
}
_line_alive() {  # <pid>:<start> -> 0 while that process lives and started then
  local p="${1%%:*}" s="${1#*:}" now
  case "$p" in ''|*[!0-9]*) return 1 ;; esac
  _slots_alive "$p" || return 1
  now="$(_slots_since "$p")"
  [ -z "$now" ] || [ -z "$s" ] || [ "$now" = "$s" ]
}

_line_root() {  # <plan> -> the project root the plan belongs to
  local d
  d="$(cd "$(dirname "${1:-}")" 2>/dev/null && pwd -P)" || return 1
  worktree_root "$d"
}
line_record() {  # <plan> -> the run's log, the record of every landing fact
  local root
  root="$(_line_root "${1:-}")" || return 1
  _wt_proofs_path "$root" "$1"
}
_line_branch() {  # <plan> -> its working-branch
  bionic_need run.sh plan_working_branch || return 1
  plan_working_branch "$1"
}
line_head() {  # <plan> -> the accepted head, the working branch's ref
  local root
  root="$(_line_root "${1:-}")" && bionic_need proof.sh proof_branch_head || return 1
  proof_branch_head "$1" "$root"
}

# shellcheck source=/dev/null
. "$_LINE_LIB_DIR/fields.sh"
line_log() {  # <plan> -> the run's log (line_record)
  line_record "${1:-}"
}
# An event type off the log's closed list is refused. RUN_LOG is set for this call alone: the poker's own globals use
# the name for a suite's output log.
line_event() {  # <plan> <ev> <key=value>... -> 0 appended, 1 not
  local plan="${1:-}" ev="${2:-}" log
  [ -n "$plan" ] && [ -n "$ev" ] || return 1
  shift 2
  log="$(line_log "$plan")" && bionic_need log.sh log_append || return 1
  RUN_LOG="$log" log_append "$ev" "$@" || return 1
}
# One writer per event type more than one place appends. A run's writer takes the run's log: a run may end where no
# plan is known.
line_published_event() { local p="${1:-}"; shift; line_event "$p" published "$@"; }   # <plan> <key=value>...
line_ready_event() { local p="${1:-}"; shift; line_event "$p" ready "$@"; }
line_break_event() { local p="${1:-}"; shift; line_event "$p" break "$@"; }
# A candidate's suites are those its change adds or changes; a caller's own `suites=` stands.
line_candidate_event() {  # <plan> <key=value>... -> 0 appended · 1 not: unwritable, or git could not read the change
  local p="${1:-}" a base="" com="" own="" s root
  shift
  for a in "$@"; do
    case "$a" in base=*) base="${a#base=}" ;; commit=*) com="${a#commit=}" ;; suites=*) own=1 ;; esac
  done
  if [ -z "$own" ]; then
    root="$(_line_root "$p")" && s="$(line_change_suites "$root" "$base" "$com")" || return 1
    set -- "$@" "suites=${s}"
  fi
  line_event "$p" candidate "$@"
}
line_change_suites() {  # <root> <base> <commit> -> `a.test.sh,b.test.sh` or none; 1 when git cannot read the change
  local paths
  paths="$(git -C "${1:-}" -c core.quotePath=false diff --name-only --no-renames --diff-filter=d "${2:-}" "${3:-}" 2>/dev/null)" \
    || return 1
  printf '%s\n' "$paths" | awk "$BIONIC_SUITE_NAME_AWK"'
    /^tests\/[^\/]+$/ && (t = suite_name(substr($0, 7))) != "" && t == substr($0, 7) { o = o (o == "" ? "" : ",") t }
    END { print (o == "" ? "none" : o) }'
}
_line_clean() {  # <value>
  local nl=$'\n' cr=$'\r'
  LINE_CLEAN="${1//|//}"
  LINE_CLEAN="${LINE_CLEAN//$nl/ }"
  LINE_CLEAN="${LINE_CLEAN//$cr/ }"
}
# A return names the log its words stand in: the caller's `log=`, else LINE_RETURN_LOG. Its values are cleaned; a refused
# append is written again with a fixed detail.
line_returned_event() {
  local p="${1:-}" a n pass
  shift
  case " $* " in *" log="*) ;; *) set -- "$@" "log=${LINE_RETURN_LOG:--}" ;; esac
  for pass in 1 2; do
    n=$#
    while [ "$n" -gt 0 ]; do
      a="$1"; shift; n=$((n - 1))
      case "$a" in detail=*) a="${a:0:307}"; [ "$pass" = 1 ] || a="detail=unrecorded, its words in ${LINE_RETURN_LOG:-its caller}" ;; esac
      _line_clean "$a"
      set -- "$@" "$LINE_CLEAN"
    done
    line_event "$p" returned "$@" && return 0
  done
  return 1
}
line_verdict_event() { local p="${1:-}"; shift; line_event "$p" verdict "$@"; }
line_run_event() {  # <run log> <key=value>... -> 0 appended, 1 not
  local log="${1:-}"
  [ -n "$log" ] && shift && bionic_need log.sh log_append || return 1
  RUN_LOG="$log" log_append run "$@"
}
line_hand_event() {  # <plan> <what> <why> [<key=value>...] -> 0 appended, 1 not written, 2 refused: no what or no why
  local plan="${1:-}" what="${2:-}" why="${3:-}" w
  w="$(printf '%s' "$why" | tr '|\r\n' '   ')"
  case "$w" in *[![:space:]]*) ;; *) w="" ;; esac
  if [ -z "$what" ] || [ -z "$w" ] || [ "$w" = - ]; then
    printf 'line: REFUSED — a hand event names what was done and why; %s carries no reason, so nothing is written\n' "${what:-the act}" >&2
    return 2
  fi
  shift 3
  line_event "$plan" hand "what=$what" "$@" "why=$w"
}

line_unjudged() {  # <plan> <tree> [<accepted>] -> unjudged, unbypassed commits in <accepted>..HEAD
  local plan="${1:-}" acc="${3:-}" rec out c
  rec="$(line_record "$plan")" || return 0
  out="$(reader_kinds "$rec" hand '(w = line_kv("what")) == "commit-unjudged" && (c = line_kv("commit")) != "" && !(c in p) { p[c] = ++q; s[q] = c }
    w == "bypass" { a = line_kv("act"); for (c in p) if (index(a, c)) delete p[c] }
    END { for (i = 1; i <= q; i++) if ((c = s[i]) in p && p[c] == i) print c }' 2>/dev/null)"
  [ -n "$out" ] || return 0
  [ -n "$acc" ] || acc="$(line_head "$plan" 2>/dev/null)" || acc=""
  for c in $out; do
    git -C "$2" merge-base --is-ancestor "$c" HEAD 2>/dev/null || continue
    [ -n "$acc" ] && git -C "$2" merge-base --is-ancestor "$c" "$acc" 2>/dev/null && continue
    printf '%s\n' "$c"
  done
}
line_unjudged_fix() {
  printf "commit its work again through the wall (git reset --soft %s^, then commit), or by a person: session-poker.sh bypass 'unjudged commit %s' --why '<reason>'" "$1" "$1"
}

# line_pr_state <root> <address> -> `<STATE> <merge commit|-> <draft|ready>` from the host; 2 and why when it cannot
# say. A draft reads OPEN and the host merges none, so the draft is read beside the state.
line_pr_state() {
  local err ans
  command -v gh >/dev/null 2>&1 || { printf 'gh, the host'"'"'s command line tool, is not on the PATH, so %s' "$(bionic_unread "the state of $2")"; return 2; }
  err="$(mktemp "${TMPDIR:-/tmp}/pr-state.XXXXXX")" || { printf 'no temporary file for gh'"'"'s errors'; return 2; }
  ans="$(cd "$1" && _line_gh pr view "$2" --json state,mergeCommit,isDraft \
    --jq '.state + " " + (.mergeCommit.oid // "-") + " " + (if .isDraft then "draft" else "ready" end)' < /dev/null 2> "$err")" \
    || { printf 'the host could not say the state of %s: %s' "$2" "$(tr '\t\n' '  ' < "$err")"; rm -f "$err"; return 2; }
  rm -f "$err"; printf '%s' "$ans"
}
_line_gh() { if declare -F host_gh >/dev/null; then host_gh "$@"; else GH_PROMPT_DISABLED=1 gh "$@"; fi; }

# THE MERGE, read against refs/remotes/origin/<integration>, else the local branch. A head the branch reaches is
# merged; a squash or rebase leaves it unreachable, so the host is asked of the recorded request.
#   line_merge_seen <plan> <root> [--fetch] -> `<verdict> TAB <commit|-> TAB <branch read> TAB <detail>`, and
#       0  merged    detail `reached`, or `host <address>`
#       1  unmerged  open or unrecorded, its merge not on the branch yet, or it lacks the working head; a draft
#                    names the person's act that ends the wait, marking it ready
#       3  closed    closed unmerged: the person's to rule
#       2  unread    a header key or working head missing, a fetch or the host failing
#   --fetch fetches first and keeps the ask `pr-closed:<branch>` (opened when closed, else closed); without it
#   nothing is written.
#   --kept <facts> hands back `line_merge_facts`' line from a log that has not moved since, so the log is not read
#   unless `_line_merge_kept` refuses the line.
line_merge_seen() {
  local plan="${1:-}" root="${2:-}" mode="" kept="" wb ib head ref name tip url pc pb pbase err ans st oid dr ask=-
  local LM_URL LM_COMMIT LM_BRANCH LM_BASE LM_ASK
  shift 2 2>/dev/null || set --
  while [ $# -gt 0 ]; do case "$1" in --fetch) mode=--fetch ;; --kept) kept="${2:-}"; shift ;; esac; shift; done
  bionic_need run.sh plan_working_branch && bionic_need proof.sh proof_branch_head && bionic_need plan.sh plan_integration_branch \
    || { printf 'unread\t-\t-\t%s\n' "$(bionic_unloaded "lib/run.sh, lib/proof.sh or lib/plan.sh")"; return 2; }
  wb="$(plan_working_branch "$plan")"; ib="$(plan_integration_branch "$plan")"
  [ -n "$wb" ] || { printf 'unread\t-\t-\tthe plan names no working branch in its header\n'; return 2; }
  [ -n "$ib" ] || { printf 'unread\t-\t-\tthe plan names no integration branch in its header\n'; return 2; }
  head="$(proof_branch_head "$plan" "$root" 2>/dev/null)" || head=""
  [ -n "$head" ] || { printf 'unread\t-\t%s\tthe working branch %s names no commit in %s\n' "$ib" "$wb" "$root"; return 2; }
  ref="refs/heads/$ib"; name="$ib"
  if git -C "$root" remote get-url origin >/dev/null 2>&1; then
    ref="refs/remotes/origin/$ib"; name="origin/$ib"
    if [ "$mode" = --fetch ]; then
      # The refspec names the remote-tracking ref alone: the fetch moves nothing under refs/heads.
      err="$(GIT_TERMINAL_PROMPT=0 git -C "$root" fetch --quiet origin "+refs/heads/$ib:refs/remotes/origin/$ib" 2>&1 >/dev/null)" \
        || { printf 'unread\t-\t%s\tthe fetch of %s from origin failed: %s\n' "$name" "$ib" "$(printf '%s' "$err" | tr '\t\n' '  ')"; return 2; }
    fi
  fi
  tip="$(git -C "$root" rev-parse --verify -q "$ref^{commit}" 2>/dev/null)" \
    || { printf 'unread\t-\t%s\t%s names no commit in %s\n' "$name" "$name" "$root"; return 2; }
  _line_merge_kept "$kept" && ask="$LM_ASK" || kept=""
  if git -C "$root" merge-base --is-ancestor "$head" "$tip" 2>/dev/null; then
    _line_merge_ask "$plan" "$root" "$mode" "$wb" close "" "$ask"
    printf 'merged\t%s\t%s\treached\n' "$tip" "$name"; return 0
  fi
  [ -n "$kept" ] || { _line_merge_kept "$(line_merge_facts "$plan" "$root" "$mode")" && ask="$LM_ASK"; }
  url="$LM_URL"; pc="$LM_COMMIT"; pb="$LM_BRANCH"; pbase="$LM_BASE"
  if [ -z "$url" ] || [ "$pb" != "$wb" ] || [ "$pbase" != "$ib" ]; then
    printf 'unmerged\t-\t%s\tno pull request of %s against %s is recorded\n' "$name" "$wb" "$ib"; return 1
  fi
  ans="$(line_pr_state "$root" "$url")" || { printf 'unread\t-\t%s\t%s\n' "$name" "$ans"; return 2; }
  read -r st oid dr <<< "$ans"
  case "$st" in
    MERGED)
      _line_merge_ask "$plan" "$root" "$mode" "$wb" close "" "$ask"
      if [ "$pc" != "$head" ]; then
        printf 'unmerged\t-\t%s\t%s was merged at %s, and the working head %s is past it\n' "$name" "$url" "${pc:0:12}" "${head:0:12}"; return 1
      fi
      if [ -n "$oid" ] && [ "$oid" != - ] && git -C "$root" merge-base --is-ancestor "$oid" "$tip" 2>/dev/null; then
        printf 'merged\t%s\t%s\thost %s\n' "$oid" "$name" "$url"; return 0
      fi
      printf 'unmerged\t-\t%s\tthe host says %s merged as %s, which %s does not hold yet\n' "$name" "$url" "${oid:0:12}" "$name"; return 1 ;;
    CLOSED)
      _line_merge_ask "$plan" "$root" "$mode" "$wb" open "$url"
      printf 'closed\t-\t%s\tthe pull request %s was closed unmerged\n' "$name" "$url"; return 3 ;;
  esac
  _line_merge_ask "$plan" "$root" "$mode" "$wb" close "" "$ask"
  if [ "$dr" = draft ]; then
    printf 'unmerged\t-\t%s\tthe pull request %s is a draft, which the host merges only once the person marks it ready: gh pr ready %s\n' "$name" "$url" "$url"
    return 1
  fi
  printf 'unmerged\t-\t%s\tthe pull request %s is %s\n' "$name" "$url" "$(printf '%s' "${st:-of no state}" | tr '[:upper:]' '[:lower:]')"
  return 1
}
# line_merge_facts <plan> <root> [--fetch] -> `merge-facts/v1|<url>|<commit>|<branch>|<base>|<ask>`, all the merge look
# reads of the run's log: the newest recorded request's fields (empty when none is recorded) and, under --fetch, the last
# state of its ask `pr-closed:<branch>`, `open`, `closed` or `none`; `-` when it is not read. Fields hold no `|`: the log's
# writer folds it.
line_merge_facts() {
  local pr l u="" c="" b="" s="" a=- k r
  pr="$(_proof_ask "$1" reader_q_pr "$1" 2>/dev/null)" || pr=""
  while IFS= read -r l; do
    case "$l" in url=*) u="${l#url=}" ;; commit=*) c="${l#commit=}" ;; branch=*) b="${l#branch=}" ;; base=*) s="${l#base=}" ;; esac
  done <<< "$pr"
  if [ "${3:-}" = --fetch ] && bionic_need run.sh plan_working_branch && bionic_need owed.sh owed_rounds \
    && k="$(line_merge_ask_key "$(plan_working_branch "$1")")" && r="$(owed_rounds "${k//./\\.}" "$1" "$2" 2>/dev/null)"; then
    a=none; [ -z "$r" ] || { r="${r##*$'\n'}"; r="${r#*$'\t'*$'\t'}"; a="${r%%$'\t'*}"; }
  fi
  printf 'merge-facts/v1|%s|%s|%s|%s|%s\n' "$u" "$c" "$b" "$s" "$a"
}
# _line_merge_kept <facts> -> 0 with LM_URL, LM_COMMIT, LM_BRANCH, LM_BASE and LM_ASK read from `line_merge_facts`' line;
# 1, each empty, for any other value: missing, short, or of another version.
_line_merge_kept() {
  local h x
  IFS='|' read -r h LM_URL LM_COMMIT LM_BRANCH LM_BASE LM_ASK x <<< "${1:-}"
  case "$h|$LM_ASK|$x" in merge-facts/v1\|open\||merge-facts/v1\|closed\||merge-facts/v1\|none\||merge-facts/v1\|-\|) return 0 ;; esac
  LM_URL=""; LM_COMMIT=""; LM_BRANCH=""; LM_BASE=""; LM_ASK=""
  return 1
}
# line_tag_commit <plan> <root> <merge read> -> the merge commit of the newest recorded request, else the merge read;
# 1 while it is not merged, 2 when the host cannot say.
line_tag_commit() {
  local pr url ans st oid
  pr="$(_proof_ask "$1" reader_q_pr "$1" 2>/dev/null)" || pr=""
  url="$(printf '%s\n' "$pr" | sed -n 's/^url=//p')"
  [ -n "$url" ] || { printf '%s' "$3"; return 0; }
  ans="$(line_pr_state "$2" "$url")" || { printf '%s' "$ans"; return 2; }
  read -r st oid _ <<< "$ans"
  case "$st|$oid" in
    "MERGED|"[0-9a-f]*) printf '%s' "$oid" ;;
    *) printf 'the release'"'"'s last pull request %s is %s, so its merge is not made yet' "$url" "$(printf '%s' "$st" | tr '[:upper:]' '[:lower:]')"; return 1 ;;
  esac
}

# THE TAG: with the release approved, the release is tagged at the merge commit and pushed. A tag standing elsewhere,
# here or on origin, is left; no push is forced; a failed push removes the tag this call made.
#   line_tag_merge <plan> <root> <commit> [--check] -> `<verdict> TAB <tag|-> TAB <words>`, and
#       0  tagged | stands (already there) | would (--check: nothing made)
#       1  none (no release, approval or commit) | left (the tag stands at another commit)
#       2  failed (origin's tags unread, or the tag or push failed; nothing left made)
line_tag_merge() {
  local plan="${1:-}" root="${2:-}" c="${3:-}" mode="${4:-}" rel tag ah here="" there="" out err made=no s
  bionic_need run.sh plan_working_branch && bionic_need proof.sh _proof_records \
    || { printf 'none\t-\t%s\n' "$(bionic_unloaded "lib/run.sh or lib/proof.sh")"; return 1; }
  rel="$(plan_frontmatter_get "$plan" release 2>/dev/null)"
  [ -n "$rel" ] || { printf 'none\t-\tno tag: the plan names no release:\n'; return 1; }
  tag="v${rel#v}"
  git check-ref-format "refs/tags/$tag" 2>/dev/null \
    || { printf 'none\t-\tno tag: the release %s is not a name a tag can have\n' "$rel"; return 1; }
  ah="$(proof_approved_head "$plan" release 2>/dev/null)" || ah=""
  [ -n "$ah" ] || { printf 'none\t%s\tno tag: the run'"'"'s log holds no release approval\n' "$tag"; return 1; }
  c="$(git -C "$root" rev-parse --verify -q "${c:-none}^{commit}" 2>/dev/null)" \
    || { printf 'none\t%s\tno tag: no merge commit was read\n' "$tag"; return 1; }
  s="${c:0:12}"
  here="$(git -C "$root" rev-parse --verify -q "refs/tags/$tag^{commit}" 2>/dev/null)" || here=""
  if git -C "$root" remote get-url origin >/dev/null 2>&1; then
    out="$(GIT_TERMINAL_PROMPT=0 git -C "$root" ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}" 2>&1)" \
      || { printf 'failed\t%s\t%s: %s\n' "$tag" "$(bionic_unread "the tags of origin")" "$(printf '%s' "$out" | tr '\t\n' '  ')"; return 2; }
    there="$(printf '%s\n' "$out" | awk '$2 ~ /\^\{\}$/ { p = $1 } $2 !~ /\^\{\}$/ { t = $1 } END { print (p != "" ? p : t) }')"
  fi
  if [ -n "$here" ] && [ "$here" != "$c" ]; then
    printf 'left\t%s\t%s stands here at %s, not at the merge commit %s; left as it is, nothing moved\n' "$tag" "$tag" "${here:0:12}" "$s"; return 1
  fi
  if [ -n "$there" ] && [ "$there" != "$c" ]; then
    printf 'left\t%s\t%s stands on origin at %s, not at the merge commit %s; left as it is, nothing moved\n' "$tag" "$tag" "${there:0:12}" "$s"; return 1
  fi
  if [ "$there" = "$c" ] || { [ "$here" = "$c" ] && ! git -C "$root" remote get-url origin >/dev/null 2>&1; }; then
    printf 'stands\t%s\t%s already stands at the merge commit %s; nothing was made\n' "$tag" "$tag" "$s"; return 0
  fi
  if [ "$mode" = --check ]; then
    printf 'would\t%s\trun would tag %s at the merge commit %s and push it\n' "$tag" "$tag" "$s"; return 0
  fi
  if [ -z "$here" ]; then
    err="$(git -C "$root" tag "$tag" "$c" 2>&1)" \
      || { printf 'failed\t%s\t%s could not be made at %s: %s\n' "$tag" "$tag" "$s" "$(printf '%s' "$err" | tr '\t\n' '  ')"; return 2; }
    made=yes
  fi
  if ! git -C "$root" remote get-url origin >/dev/null 2>&1; then
    printf 'tagged\t%s\t%s at the merge commit %s; no remote named origin, so nothing was pushed\n' "$tag" "$tag" "$s"; return 0
  fi
  err="$(GIT_TERMINAL_PROMPT=0 git -C "$root" push --quiet origin "refs/tags/$tag:refs/tags/$tag" 2>&1)" || {
    [ "$made" = yes ] && git -C "$root" tag -d "$tag" >/dev/null 2>&1
    printf 'failed\t%s\tthe push of %s to origin failed: %s; no tag was left made\n' "$tag" "$tag" "$(printf '%s' "$err" | tr '\t\n' '  ')"; return 2
  }
  printf 'tagged\t%s\t%s at the merge commit %s, pushed to origin\n' "$tag" "$tag" "$s"
  return 0
}
# line_ask_key <prefix> <branch> -> the one maker of the pr: and pr-closed: keys open asks are found by
line_ask_key() { printf '%s:%s' "$1" "$(printf '%s' "$2" | LC_ALL=C tr -c 'A-Za-z0-9._-' ':')"; }
line_merge_ask_key() { line_ask_key pr-closed "$1"; }   # <working branch>
# _line_merge_ask <plan> <root> <mode> <working branch> <open|close> [<address>] [<ask's state>] -> always 0; acts under
# --fetch alone. A close with the ask known `closed` or `none` (`line_merge_facts`) has nothing to close, so reads nothing.
_line_merge_ask() {
  [ "$3" = --fetch ] && bionic_need owed.sh owed_close || return 0
  case "$5|${7:-}" in close\|closed|close\|none) return 0 ;; esac
  local key sid="${CLAUDE_CODE_SESSION_ID:-}"; key="$(line_merge_ask_key "$4")"
  # With no session, this process's id stands in, so sibling subshells never share one.
  [ -n "$sid" ] || { bionic_need root.sh bionic_id && bionic_id && sid="merge-seen-${BIONIC_ID//./-}"; } || return 0
  case "$5" in
    open) OWED_ROOT="$2" OWED_PLAN="$1" OWED_SID="$sid" owed_open --answers - "$key" \
            "the pull request was closed unmerged" \
            "$6 of $4 was closed without a merge: reopen it, or park the run with a ## Wake Note" >/dev/null 2>&1 ;;
    close) OWED_ROOT="$2" OWED_PLAN="$1" OWED_SID="$sid" owed_close "$key" "merge-seen" >/dev/null 2>&1 ;;
  esac
  return 0
}

line_held() {  # <run log> -> 0 when the log stands, in the home or at its address (lib/log.sh `log_file`), no link
  [ -n "$1" ] && bionic_need log.sh log_file && log_file "$1" && [ ! -L "$_LOG_FILE" ]
}
line_untold() { printf 'could not tell: %s%s\n' "$(bionic_unread "the run's kept answers")" "${1:+ — $1}"; return 2; }

LINE_ENTRY_EVENTS=ready,candidate,stalled,verdict,returned,published,standing
line_standing_open() {
  bionic_need reader.sh reader_filter || return 2
  reader_filter "${1:-}" standing,verdict state '$1 == "standing" { printf "%s\t%s\t%s\t%s\n", line_kv("suite"), line_kv("head"), ((c = line_kv("cause")) == "" ? "-" : c), ((l = line_kv("log")) == "" ? "-" : l) }'
}
# line_slow_open <record> -> `<suite> TAB <seconds>` per suite whose newest timed landing run took more than
# LINE_SUITE_BAR seconds, by file name in the order first run. A suite is slow until a landing run of it comes in under
# the limit; a regression verdict, a stopped run (`actual=-`) or a discarded one times no landing.
line_slow_open() {
  reader_kinds "${1:-}" verdict -v bar="$LINE_SUITE_BAR" "$_READER_VERDICT_AWK"'
    line_kv("kind") != "regression" && !run_killed(line_kv("result")) && (a = line_kv("actual")) ~ /^[0-9]+$/ {
      s = line_kv("suite"); sub(/.*\//, "", s); if (!(s in t)) o[++n] = s; t[s] = a + 0 }
    END { for (i = 1; i <= n; i++) if (t[o[i]] > bar + 0) printf "%s\t%s\n", o[i], t[o[i]] }'
}
line_open_said() {
  case "$1" in
    slow) printf 'slow %s %ss at its last landing: over ten minutes, split it\n' "$2" "$3" ;;
    standing) printf 'standing red %s at %s: its failing lines fail at the accepted head too\n' "$2" "${3:0:8}" ;;
  esac
}

# _line_fold <record> -> per open entry, in record order, tab-separated:
#   row name commit carrier candidate cbase cat outcome suites branch tree greens (suites green or absent)
_line_fold() {
  bionic_need reader.sh reader_filter || return 2
  reader_filter "$1" "$LINE_ENTRY_EVENTS" state '
    $1 == "row" && (a = line_kv("open")) != "" {
      op[++n] = a; rowof[n] = line_kv("row"); name[n] = line_kv("name"); com[n] = line_kv("commit"); car[n] = line_kv("carrier")
      if (car[n] == "") car[n] = (line_kv("sid") != "" ? "-" : "none")
      sui[n] = line_kv("suites"); debt[n] = line_kv("debt"); br[n] = line_kv("branch"); tr[n] = line_kv("tree"); stl[n] = line_kv("stalled") != ""
      cand[n] = line_kv("cand"); if (cand[n] != "") { cbase[n] = line_kv("cbase"); cat[n] = line_kv("cat") }
    }
    $1 == "seen" { v[line_kv("row"), line_kv("commit"), line_kv("suite")] = line_kv("result") }
    $1 == "standing" { stand[line_kv("head"), line_kv("suite")] = 1 }
    END {
      for (i = 1; i <= n; i++) { for (j = i; j > 1 && op[q[j - 1]] > op[i]; j--) q[j] = q[j - 1]; q[j] = i }
      for (i = 1; i <= n; i++) {
        e = q[i]; c = cand[e]
        if (stl[e]) out = "stalled"
        else if (c == "") out = "waiting"
        else {
          miss = 0; unx = 0; dec = 0; std = 0
          s = sui[e]
          if (s != "none" && s != "") {
            m = split(s, names, ",")
            for (j = 1; j <= m; j++) {
              r = v[rowof[e], c, names[j]]
              if (r == "green" || r == "absent") { grn[e]++; continue }
              if (r == "red") {
                if (names[j] == debt[e]) dec = 1
                else if ((cbase[e], names[j]) in stand) std = 1
                else unx = 1
              } else miss = 1
            }
          }
          if (miss || unx) out = "proving"; else if (std) out = "standing"; else if (dec) out = "declared"; else out = "green"
        }
        printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%d\n", rowof[e], name[e], com[e], car[e], \
          (c == "" ? "-" : c), (cbase[e] == "" ? "-" : cbase[e]), (cat[e] == "" ? "-" : cat[e]), out, \
          (sui[e] == "" ? "none" : sui[e]), br[e], tr[e], grn[e]
      }
    }' 2>/dev/null
}

# The fold with presence and base applied: line_state's eight fields, then carrier cbase cat branch tree.
_line_entries() {  # <record> <accepted head>
  local rec="$1" head="$2" row name com car cand cbase cat out sui br tr _gr present
  while IFS=$'\t' read -r row name com car cand cbase cat out sui br tr _gr; do
    [ -n "$row" ] || continue
    if [ "$car" = - ] || _line_alive "$car"; then present=yes; else present=no; fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$row" "$name" "$com" "$present" "${head:--}" "$cand" "$out" "$sui" "$car" "$cbase" "$cat" "$br" "$tr"
  done <<EOF
$(_line_fold "$rec")
EOF
}

_line_lock_dir() { printf '%s/publish.lock' "${1%/*}"; }   # <record> -> the lock's directory
_line_lock_live() { _line_held_live "$(_line_lock_dir "$1")"; }   # <record> -> 0 when a live holder has the publish lock
_line_held_live() {  # <lock dir> -> 0 when the `<pid>:<start>` its holder file names lives
  local h=""
  { read -r h < "$1/holder"; } 2>/dev/null
  [ -n "$h" ] && _line_alive "$h"
}

_line_count_git() {  # <plan> <record> <root> <accepted head>
  local plan="$1" rec="$2" root="$3" head="$4" named last row com tr rec_row cell tree own c brought="" landed
  [ -n "$head" ] && line_held "$rec" || return 0
  named="$(reader_kinds "$rec" published '{ c = line_kv("commit"); if (c != "") print c
    c = line_kv("numbers"); if (c != "") print c }' 2>/dev/null)"
  case $'\n'"${named}"$'\n' in *$'\n'"${head}"$'\n'*) return 0 ;; esac
  _line_lock_live "$rec" && return 0
  while IFS=$'\t' read -r row _ com _ _ _ _ _ _ _ tr _; do
    [ -n "$row" ] && [ -n "$com" ] || continue
    git -C "$root" merge-base --is-ancestor "$com" "$head" 2>/dev/null && _line_own_in "$root" "$tr" "$com" \
      && line_published_event "$plan" "row=${row}" "commit=${head}" kind=git by=- why=- >/dev/null
  done <<EOF
$(_line_fold "$rec")
EOF
  last="$(printf '%s\n' "$named" | awk 'NF { l = $0 } END { print l }')"
  [ -n "$last" ] || last="$(git -C "$root" rev-parse --verify -q "${head}^1" 2>/dev/null)"
  bionic_need units.sh units_rows || return 0
  landed="$(reader_kinds "$rec" published '{ print line_kv("row") }' 2>/dev/null)"
  while IFS= read -r rec_row; do
    row="$(units_field "$rec_row" id)"; cell="$(units_field "$rec_row" worktree)"
    case "$row" in ''|*[[:space:]\|]*) continue ;; esac
    case "$cell" in ''|-|—) continue ;; /*) tree="$cell" ;; *) tree="${root}/${cell#./}" ;; esac
    [ -d "$tree" ] || continue
    case $'\n'"$landed"$'\n' in *$'\n'"$row"$'\n'*) continue ;; esac
    own="$(_line_own "$tree")"
    [ -n "$own" ] || continue
    [ -n "$brought" ] || brought="$(git -C "$root" rev-list "$head" ${last:+"^$last"} -- 2>/dev/null)" || continue
    for c in $own; do
      case $'\n'"$brought"$'\n' in *$'\n'"$c"$'\n'*)
        line_published_event "$plan" "row=${row}" "commit=${head}" kind=git by=- why=- >/dev/null; break ;; esac
    done
  done <<EOF
$(units_rows "$plan" 2>/dev/null)
EOF
}

# A row's own commits: those its tree's HEAD reflog says it made. A reset, checkout, rebase start or merge moves it onto
# others' work, so none is; nor is any entry git writes as a fast-forward (`cherry-pick: fast-forward`,
# `rebase: fast-forward`, `merge x: Fast-forward`), which only moves the tree onto a commit that already stood. A tree
# with no reflog shows none, and its row lands through ready.
_line_own() {  # <tree> -> one commit per line
  local c s
  [ -n "$1" ] && [ -d "$1" ] || return 0
  while read -r c s; do
    case "$s" in 'commit (merge):'*|*': fast-forward'|*': Fast-forward') ;;
      commit:*|'commit ('*|cherry-pick:*|revert:*|am:*|*' (pick):'*|*' (squash):'*|*' (fixup):'*|*' (reword):'*|*' (continue):'*)
        printf '%s\n' "$c" ;;
    esac
  done <<EOF
$(git -C "$1" log -g --format='%H %gs' HEAD -- 2>/dev/null)
EOF
}
_line_own_in() {  # <root> <tree> <commit> -> 0 when the commit is, or holds, one its tree made
  local c
  for c in $(_line_own "$2"); do
    [ "$c" = "$3" ] || git -C "$1" merge-base --is-ancestor "$c" "$3" 2>/dev/null && return 0
  done
  return 1
}

line_state() {  # <plan> -> the open entries (THE FOLD)
  local plan="${1:-}" rec root head
  rec="$(line_record "$plan")" || return 1
  root="$(_line_root "$plan")" || return 1
  head="$(line_head "$plan")" || head=""
  _line_count_git "$plan" "$rec" "$root" "$head"
  _line_entries "$rec" "$head" | cut -f1-8
}

# The candidate: the row's commit merged --no-ff onto <base>. A conflict prints its files, aborts and returns 1.
line_build() {  # <landing tree> <base> <row commit> <branch> -> candidate | files
  local t="$1" said files
  landing_tree_point "$t" "$2" || return 2
  if said="$(LC_ALL=C git -C "$t" merge --no-ff -q -m "merge ${4} (land)" "$3" 2>&1)"; then
    git -C "$t" rev-parse --verify -q HEAD
    return 0
  fi
  files="$(git -C "$t" diff --name-only --diff-filter=U 2>/dev/null | _line_five)"
  git -C "$t" merge --abort >/dev/null 2>&1
  printf '%s' "${files:-${said%%$'\n'*}}"
  return 1
}
_line_five() { head -5 | paste -sd, -; }
# A git with no `merge-tree --write-tree` merges in a landing tree.
_line_merge_try() {  # <root> <head> <commit> -> 0 · 1 conflict, its files · 2
  local out rc lt
  out="$(git -C "$1" merge-tree --write-tree --name-only --no-messages "$2" "$3" 2>/dev/null)"; rc=$?
  case "$rc:${out%%$'\n'*}" in
    0:*) return 0 ;;
    1:*[!0-9a-f]*|1:) ;;
    1:*) printf '%s\n' "$out" | sed '1d;/^$/d' | _line_five; return 1 ;;
  esac
  lt="$(landing_tree_take "$1")" || return 2
  out="$(line_build "$lt" "$2" "$3" "$3")"; rc=$?
  landing_tree_free "$lt"
  case $rc in 0) return 0 ;; 1) printf '%s\n' "$out"; return 1 ;; esac
  return 2
}

# --- the publish
# THE PUBLISH LOCK: `<record dir>/publish.lock`, its `holder` `<pid>:<start>`; a dead holder's lock is taken over. A
# wait past BIONIC_LINE_LOCK_WAIT seconds (900) is rc 75.
_line_lock_take() {  # <lock dir> <row> -> 0 held (by this shell), 75 when the wait ran out
  local lk="$1" i=0 n
  n="${BIONIC_LINE_LOCK_WAIT:-900}"; case "$n" in ''|*[!0-9]*) n=900 ;; esac
  _line_me
  while ! _slots_take_one "${lk%/*}" "$lk" "${LINE_ME%%:*}" "publish"; do
    i=$((i + 1))
    if [ "$i" -gt $((n * 10)) ]; then printf 'BUSY %s — publish.lock held by %s\n' "$2" "$(cat "$lk/holder" 2>/dev/null)"; return 75; fi
    sleep 0.1
  done
  printf '%s\n' "$LINE_ME" > "$lk/holder"
}
# Each refusing step of the publish says why, drops the lock and returns its code.
_line_stands() {  # <root> <cbase> <head> <candidate> -> 0 apart · 1 a path shared (LINE_SHARED) or <cbase> off <head>
  local h c
  LINE_SHARED=""
  git -C "$1" merge-base --is-ancestor "$2" "$3" 2>/dev/null && h="$(git -C "$1" diff --no-renames --name-only "$2" "$3")" \
    && c="$(git -C "$1" diff --no-renames --name-only "$2" "$4")" || return 1
  _line_shared "$h" "$c"
}
# The first path both lists hold, in LINE_SHARED. A registry file (lib/units.sh REGISTRY_FILES) is shared by every row
# that adds a test and read by no test, so sharing it is sharing nothing, as the scheduler counts it too. Unloaded, the
# list is empty and every shared path counts.
_line_shared() {  # <moved paths> <change paths>, one a line -> 0 none shared · 1 LINE_SHARED
  bionic_need units.sh units_rows || :
  LINE_SHARED="$(awk -v reg=" ${REGISTRY_FILES:-} " 'NR == FNR { s[$0]; next }
    $0 != "" && ($0 in s) && !index(reg, " " $0 " ") { print; exit }' <(printf '%s\n' "$1") <(printf '%s\n' "$2"))"
  [ -z "$LINE_SHARED" ]
}
# Sets LINE_CAUSE, the word the next candidate names as why it was built, and the restand's REBUILD line ends with it.
_line_restand() {  # <plan> <rec> <root> <lock> <head> <row> <entry> -> 0 LINE_CAND · 3 · 2
  local com cand out cbase br lt c rc why=""
  IFS=$'\t' read -r _ _ com _ _ cand out _ _ cbase _ br _ <<< "$7"
  LINE_CAND="$cand"; _line_cause_put moved
  case "$cand" in ''|-) why="it has no candidate on the line"; _line_cause_put first ;; *) [ "$cbase" != "$5" ] || return 0 ;; esac
  case "$why:$out" in
    :declared|:standing) why="its red is judged against the head it was built on"
      _line_cause_put "$out" "suite=$(_line_reds "$2" "$6" "$cand")" ;;
    :*) if _line_stands "$3" "$cbase" "$5" "$cand"; then :
        elif [ -n "$LINE_SHARED" ]; then why="${LINE_SHARED} changed on the head since its check"; _line_cause_put shared "paths=${LINE_SHARED}"
        else why="its base changed on the head since its check"; _line_cause_put base
        fi ;;
  esac
  if [ -z "$why" ]; then
    lt="$(landing_tree_take "$3")" || { _line_lock_drop "$4"; _wt_refuse "landing-tree-unavailable root=${3}"; return 2; }
    c="$(line_build "$lt" "$5" "$com" "$br")"; rc=$?
    landing_tree_free "$lt"
    case $rc in
      0) line_candidate_event "$1" "row=${6}" "base=${5}" "commit=${c}" "tree=${lt}" "cause=${LINE_CAUSE}" >/dev/null \
           && _line_carry_greens "$1" "$2" "$6" "$cand" "$c" \
           || { _line_lock_drop "$4"; _line_unwritable "$2" "$br"; return 2; }
         LINE_CAND="$c"; return 0 ;;
      1) why="${c} changed on the head since its check"; _line_cause_put conflict "paths=${c}" ;;
      *) _line_lock_drop "$4"; _wt_refuse "landing-tree-unpointable tree=${lt} base=${5}"; return 2 ;;
    esac
  fi
  _line_lock_drop "$4"; printf 'REBUILD %s — %s; cause=%s%s\n' "$6" "$why" "$LINE_CAUSE" "${LINE_CAUSE_AT:+ $LINE_CAUSE_AT}"; return 3
}
# A candidate's cause: LINE_CAUSE, a word, and LINE_CAUSE_AT, its `paths=` or `suite=` field or empty. The field loses
# the `|` and line breaks the log refuses, so a strange path never makes a candidate unwritable.
_line_cause_put() {  # <word> [<paths=…|suite=…>]
  _line_clean "${2:-}"
  LINE_CAUSE="$1"; LINE_CAUSE_AT="$LINE_CLEAN"
}
# The cause a check heard in its publish's words, which reach it through a subshell no variable crosses: the row's last
# REBUILD line's `cause=`, else moved, a head that moved past the candidate's base with no judgment said.
_line_cause_heard() {  # <row> <publish's words>
  local l t
  _line_cause_put moved
  l="$(printf '%s\n' "$2" | awk -v p="REBUILD $1 " 'index($0, p) == 1 { l = $0 } END { print l }')"
  case "$l" in *"; cause="*) t="${l##*"; cause="}" ;; *) return 0 ;; esac
  case "${t%% *}" in ''|*[!a-z]*) return 0 ;; esac
  case "$t" in *" "*) _line_cause_put "${t%% *}" "${t#* }" ;; *) _line_cause_put "$t" ;; esac
}
_line_reds() {  # <rec> <row> <candidate>
  reader_kinds "$1" verdict -v r="$2" -v c="$3" '
    line_kv("row") == r && line_kv("commit") == c && (s = line_kv("suite")) != "" { if (!(s in v)) q[++n] = s; v[s] = line_kv("result") }
    END { for (i = 1; i <= n; i++) if (v[q[i]] == "red") o = o (o == "" ? "" : ",") q[i]; print o }' 2>/dev/null
}
_line_carry_greens() {  # <plan> <rec> <row> <from> <to>
  local s v l a p t
  reader_kinds "$2" verdict -v r="$3" -v k="$4" '
    function nd(x) { return x == "" ? "-" : x }
    line_kv("row") == r && line_kv("commit") == k { if (!((s = line_kv("suite")) in v)) q[++n] = s
      v[s] = line_kv("result") "\t" nd(line_kv("log")) "\t" nd(line_kv("admitted")) "\t" nd(line_kv("promised")) "\t" nd(line_kv("actual")) }
    END { for (i = 1; i <= n; i++) if (v[s = q[i]] ~ /^(green|absent)\t/) print s "\t" v[s] }' 2>/dev/null \
  | while IFS=$'\t' read -r s v l a p t; do
      LINE_CARRIED="$4" LINE_WIDTH=- LINE_ASKED="" LINE_REUSED="" LINE_PROBE="" \
        _line_verdict_put "$1" "$3" "$5" "$s" "$v" "$l" "$a" "$p" "$t" >/dev/null || exit 1
    done
}
_line_guard() {  # <plan> <row> <root> <head> <candidate> <writer tree> <writer branch> <onto> <lock> -> 0, or 6
  local why
  why="$(_wt_bionic_committed "$3" "$4" "$5")" || return 0
  why="${why%/}"
  _wt_refuse_bionic "$6" "$7" "$8" "${why%% *}" "${why#* }" "$(_wt_bionic_kind "$3" "$4")"
  line_returned_event "$1" "row=${2}" why=guard "detail=${why#* }" >/dev/null
  _line_lock_drop "$9"; return 6
}
_line_lock_drop() { _slots_drop "${1%/*}" "$1"; }   # <lock dir>

# A live run in the checkout: an admitted, unended gate request with that `tree=` and a live holder, or a
# `tests/run.sh` there. A run in a checkout nested in it holds nothing.
_line_live_run() {  # <root> <checkout> -> what holds it
  local root="$1" co="$2" row nested
  bionic_need gate.sh gate_ask && _gate_pass "${BIONIC_GATE_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate}"/requests/* || _G_ROWS=""
  while IFS= read -r row; do
    _gate_take "$row" && [ -n "$_R_admitted" ] && [ -z "$_R_ended" ] || continue
    [ "$(_wt_abs "$_R_tree" 2>/dev/null)" = "$co" ] || continue
    _gate_open || continue
    printf 'request %s key=%s tree=%s' "${_G_FILE##*/}" "$_R_key" "$co"; return 0
  done <<< "$_G_ROWS"
  nested="$(_line_nested "$root" "$co")"
  _wt_busy_suite "$co" "" "$nested"
}
_line_nested() {  # <root> <checkout> -> every other checkout git lists inside it, one per line
  local f
  while IFS= read -r f; do
    f="$(_wt_abs "$f" 2>/dev/null)" || continue
    [ "$f" != "$2" ] || continue
    case "$f/" in "$2"/*) printf '%s\n' "$f" ;; esac
  done <<EOF
$(_wt_checkouts "$1" | cut -f2)
EOF
}

# A checkout moved: the main or the branch's checkout's HEAD has a reflog entry after the candidate's time, a
# publish's own (`line: publish`) aside. Git's time is whole seconds: the candidate's own second is not counted.
_line_moved() {  # <root> <checkout or empty> <candidate's at=> -> the checkout that moved
  local c t s
  for c in "$1" ${2:+"$2"}; do
    while IFS=$'\t' read -r t s; do
      t="${t#HEAD@\{}"; t="${t%\}}"
      [ -n "$t" ] || continue
      [[ "$t" > "$3" ]] || break
      case "$s" in "line: publish"*) continue ;; esac
      printf '%s' "$c"; return 0
    done <<EOF
$(TZ=UTC0 git -C "$c" log -g --format='%gd%x09%gs' --date=format-local:%Y-%m-%dT%H:%M:%SZ HEAD 2>/dev/null)
EOF
  done
  return 1
}

# A seam for tests: before the fast-forward, make `<dir>/<row>.at-publish`, wait up to ten minutes for `<dir>/<row>.go`.
_line_pause() {  # <row>
  local d="${BIONIC_LINE_PAUSE_BEFORE_PUBLISH:-}" i=0
  [ -n "$d" ] || return 0
  : > "$d/$1.at-publish"
  while [ ! -e "$d/$1.go" ] && [ "$i" -lt 6000 ]; do sleep 0.1; i=$((i + 1)); done
}

# The row's writer gains `landed=<40-hex> landed_at=<ISO-UTC>` on
# the session's roster. Sets LINE_MARKED to the name marked, empty when the roster has no writer for the row.
_line_roster_mark() {  # <plan> <root> <row> <commit> <at>
  local roster
  LINE_MARKED=""
  [ -n "$LINE_SID" ] || return 0
  bionic_need roster.sh roster_mark_landed || return 0
  roster="$(roster_path "${2%/}" "$LINE_SID")"
  line_row_writer "$roster" "$1" "$3" || return 0
  roster_mark_landed "$roster" "$LINE_WRITER" "$4" "$5" && LINE_MARKED="$LINE_WRITER"
}

# A release row (a doc row at step 7 or later) prints the judge's basis of its candidate, `COVER <row> <candidate>
# release` or `… owes outside=<paths>`: a line for the person, never a refusal.
_line_release_rows() {  # <plan> -> the id of each doc row at step 7 or later, one a line
  local rec s
  bionic_need units.sh units_rows || return 1
  while IFS= read -r rec; do
    [ -n "$rec" ] && [ "$(units_field "$rec" kind)" = doc ] || continue
    s="$(units_field "$rec" step)"
    case "$s" in ''|*[!0-9]*) continue ;; esac
    [ "$s" -lt 7 ] || printf '%s\n' "$(units_field "$rec" id)"
  done <<EOF
$(units_rows "$1" 2>/dev/null)
EOF
}
_line_release_row() {  # <plan> <row> -> 0 when the row is a release row
  local r
  while IFS= read -r r; do
    [ "$r" != "$2" ] || return 0
  done <<EOF
$(_line_release_rows "$1")
EOF
  return 1
}
_line_cover() {  # <plan> <row> <root> <accepted head> <candidate>
  local b
  _line_release_row "$1" "$2" && bionic_need proof.sh proof_door_cover || return 0
  b="$(proof_door_cover "$3" "$4" "$5")" || return 0
  case "$b" in
    owes*) printf 'COVER %s %s owes outside=%s — the release row touches paths outside the release set, so the judge reads its merge as owing and no reading reaches past it; land them in a row of their own, or add them to the set (lib/proof.sh _proof_release_path)\n' "$2" "$5" "${b#*	}" ;;
    *) printf 'COVER %s %s %s\n' "$2" "$5" "$b" ;;
  esac
}

# THE RELEASE NUMBERS: the release check refuses a landing `### The landing numbers` does not hold, so after a release
# row has published each landing re-renders the block into the candidate's CHANGELOG.md, a commit in the object store
# alone. The instant is one second back: the record has whole seconds, so every folded line precedes it and a
# re-render matches. Nothing is made for the release row, a plan with no `release:`, or an entry with no block.
# _line_release_landed <plan> <record> -> the first release row, in table order, the record holds a landing of; 2 the
# record unread, which is no answer that none landed
_line_release_landed() {
  local r lands
  bionic_need units.sh units_rows || return 0
  lands="$(set -o pipefail; units_record_landings "$2" | cut -f2)" || return 2
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    if /usr/bin/grep -qxF "$r" <<< "$lands"; then printf '%s\n' "$r"; return 0; fi
  done <<EOF
$(_line_release_rows "$1")
EOF
  return 0
}
_line_numbers() {  # <plan> <record> <root> <row> <candidate> -> 0 LINE_NUMBERS made or nothing to make · 1 LINE_NUMBERS_SAID
  local plan="$1" rec="$2" root="$3" row="$4" cand="$5" landed="" ver tmp now on note mode blob tree c jt rn nrc
  LINE_NUMBERS=""; LINE_NUMBERS_SAID=""
  _line_release_row "$plan" "$row" && return 0
  landed="$(_line_release_landed "$plan" "$rec")" \
    || { LINE_NUMBERS_SAID="$(bionic_unread "the run's log ${rec}"), so no release row can be told landed"; return 1; }
  [ -n "$landed" ] || return 0
  bionic_need run.sh plan_working_branch || { LINE_NUMBERS_SAID="$(bionic_unloaded lib/run.sh)"; return 1; }
  ver="$(plan_frontmatter_get "$plan" release)"
  [ -n "$ver" ] || return 0
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/line-numbers.XXXXXX")" || { LINE_NUMBERS_SAID="no temporary directory"; return 1; }
  git -C "$root" show "${cand}:CHANGELOG.md" > "$tmp/old" 2>/dev/null || { rm -rf "$tmp"; return 0; }
  awk -v v="## ${ver} " '/^## / { inb = (index($0, v) == 1) }
    inb && /^### / { t = $0; sub(/[[:space:]]+$/, "", t); if (t == "### The landing numbers") f = 1 }
    END { exit !f }' "$tmp/old" || { rm -rf "$tmp"; return 0; }
  now="$(clock_epoch)"
  on="$(epoch_iso "$((now - 1))")"
  # The candidate's own renderer, the one the release check holds the entry to; in a project holding none, the plugin's.
  jt=""; rn="$(plugin_root 2>/dev/null)/hooks/session-poker.sh"
  if git -C "$root" cat-file -e "${cand}:hooks/session-poker.sh" 2>/dev/null; then
    if ! jt="$(landing_tree_take "$root")" || ! landing_tree_point "$jt" "$cand"; then
      [ -z "$jt" ] || landing_tree_free "$jt"
      LINE_NUMBERS_SAID="no landing tree can be checked out at the candidate ${cand} to render with its release-note"
      rm -rf "$tmp"; return 1
    fi
    rn="${jt}/hooks/session-poker.sh"
  fi
  note="$(cd "$root" 2>/dev/null && bash "$rn" release-note --at "$cand" --on "${on:-unreadable}" "$plan" 2>&1)"; nrc=$?
  [ -z "$jt" ] || landing_tree_free "$jt"
  if [ "$nrc" -ne 0 ]; then
    LINE_NUMBERS_SAID="${note:-release-note printed nothing}"; rm -rf "$tmp"; return 1
  fi
  printf '%s\n' "$note" > "$tmp/note"
  # The numbers part, to the next heading of another name, gives way to the block and one blank line.
  awk -v v="## ${ver} " -v nf="$tmp/note" '
    function put(   l) { while ((getline l < nf) > 0) print l; print ""; inp = 0; done = 1 }
    /^###? / { t = $0; sub(/[[:space:]]+$/, "", t)
      if (inp && t != "### The landing numbers") put()
      if (substr($0, 1, 3) == "## ") inb = (index($0, v) == 1)
      else if (inb && !done && t == "### The landing numbers") { inp = 1; next } }
    inp { next }
    { print }
    END { if (inp) put() }' "$tmp/old" > "$tmp/new" \
  && mode="$(git -C "$root" ls-tree "$cand" CHANGELOG.md 2>/dev/null | awk '{ print $1 }')" \
  && blob="$(git -C "$root" hash-object -w --path CHANGELOG.md "$tmp/new" 2>&1)" \
  && GIT_INDEX_FILE="$tmp/index" git -C "$root" read-tree "$cand" >/dev/null 2>&1 \
  && GIT_INDEX_FILE="$tmp/index" git -C "$root" update-index --cacheinfo "${mode:-100644},${blob},CHANGELOG.md" >/dev/null 2>&1 \
  && tree="$(GIT_INDEX_FILE="$tmp/index" git -C "$root" write-tree 2>&1)" \
  && c="$(git -C "$root" commit-tree "$tree" -p "$cand" -m "line: release numbers ${row}" 2>&1)" \
  || { LINE_NUMBERS_SAID="the numbers commit on ${cand} cannot be made: ${c:-${tree:-${blob:-git refused}}}"; rm -rf "$tmp"; return 1; }
  rm -rf "$tmp"
  LINE_NUMBERS="$c"
}

# THE REVIEWS PART: a fixed first line, then a bullet per review proof and waiver the reader holds, in its order. The
# judge covers a commit of the part only while it is byte-equal to this render.
line_reviews_part() {  # <plan> -> the rendered part, heading to its closing blank line; nothing when it lists nothing; 2 unread
  local f
  bionic_need proof.sh _proof_records || return 1
  f="$(_proof_ask "$1" reader_q_reviews "$1")" || return 2
  printf '%s\n' "$f" | awk -F'|' "$(proof_fact_awk)"'
    function base(p,   n, e) { n = split(p, e, "/"); return e[n] }
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION != "" {
      at = line_kv("at")
      b[++n] = sprintf("- %s review%s: %s at %s by %s%s%s", PROOF_QUESTION, (PROOF_SCOPE != "" ? ", " PROOF_SCOPE : ""),
        PROOF_RESULT, substr(PROOF_HEAD, 1, 8), PROOF_READER, (at != "" ? ", " at : ""),
        (PROOF_EVIDENCE != "" ? " (`" base(PROOF_EVIDENCE) "`)" : ""))
      next
    }
    ev() == "waiver" && line_kv("question") != "" {
      at = line_kv("at"); said = line_kv("said")
      b[++n] = sprintf("- %s review: waived at %s by %s%s%s", line_kv("question"), substr(line_kv("head"), 1, 8), line_kv("by"),
        (at != "" ? ", " at : ""), (said != "" ? ": \"" said "\"" : ""))
    }
    END {
      if (!n) exit
      print "### The reviews"; print ""
      # the first line is kept word for word: a part already committed stays byte-equal to its render
      print "Rendered from the plan'"'"'s review and waiver lines, in the order they were registered."; print ""
      for (i = 1; i <= n; i++) print b[i]
      print ""
    }'
}
# line_entry_part <changelog> <version> <part file> <heading> [<heading>…] -> the changelog with the part in place of
# the entry's <heading> part, else before the first later heading named, else at the entry's end; nothing else moves.
line_entry_part() {
  local cl="$1" v="$2" pf="$3" h="$4"; shift 4
  awk -v v="## $v " -v pf="$pf" -v h="### $h" -v before="$(printf '|### %s' "$@")|" '
    function put(   l) { if (last != "") print ""; while ((getline l < pf) > 0) print l; close(pf); done = 1; last = "" }
    /^## / { if (inb && !done) put(); inb = (index($0, v) == 1); inp = 0 }
    /^### / {
      t = $0; sub(/[[:space:]]+$/, "", t); inp = 0
      if (inb && t == h) { if (!done) put(); inp = 1; next }
      if (inb && !done && index(before, "|" t "|")) put()
    }
    inp { next }
    { print; last = $0 }
    END { if (inb && !done) put() }' "$cl"
}
# line_reviews_state <plan> <root> <commit> <name> <out file> -> LINE_RV_STATE for <commit>'s CHANGELOG.md: `none`
# (why in LINE_RV_SAID), `listed` (already rendered) or `renders` (<out file> holds it rendered); LINE_RV_VER the
# release, LINE_RV_N the bullets. rc 1 with LINE_RV_SAID when the render cannot run. <name> is the commit's word.
LINE_RV_STATE=""; LINE_RV_VER=""; LINE_RV_N=0; LINE_RV_SAID=""
line_reviews_state() {
  local plan="$1" root="$2" c="$3" nm="$4" out="$5" tmp
  LINE_RV_STATE=none; LINE_RV_VER=""; LINE_RV_N=0; LINE_RV_SAID=""
  bionic_need run.sh plan_working_branch || { LINE_RV_SAID="$(bionic_unloaded lib/run.sh)"; return 1; }
  LINE_RV_VER="$(plan_frontmatter_get "$plan" release)"
  [ -n "$LINE_RV_VER" ] || { LINE_RV_SAID="the plan names no release:"; return 0; }
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/line-reviews.XXXXXX")" || { LINE_RV_SAID="no temporary directory"; return 1; }
  if ! git -C "$root" show "${c}:CHANGELOG.md" > "$tmp/old" 2>/dev/null; then
    rm -rf "$tmp"; LINE_RV_SAID="$nm holds no CHANGELOG.md"; return 0
  fi
  if ! /usr/bin/grep -q "^## ${LINE_RV_VER} " "$tmp/old"; then
    rm -rf "$tmp"; LINE_RV_SAID="CHANGELOG.md on $nm holds no ## $LINE_RV_VER entry"; return 0
  fi
  line_reviews_part "$plan" > "$tmp/part"; case $? in
    0) ;;
    2) rm -rf "$tmp"; LINE_RV_SAID="$(bionic_unread "the run's facts"), so its reviews are not rendered; run again"; return 1 ;;
    *) rm -rf "$tmp"; LINE_RV_SAID="$(bionic_unloaded lib/proof.sh)"; return 1 ;;
  esac
  LINE_RV_N="$(/usr/bin/grep -c '^- ' "$tmp/part" | tr -d ' ')"
  [ "${LINE_RV_N:-0}" -gt 0 ] || { rm -rf "$tmp"; LINE_RV_N=0; LINE_RV_SAID="the plan registers no review and no waiver"; return 0; }
  line_entry_part "$tmp/old" "$LINE_RV_VER" "$tmp/part" 'The reviews' 'Known limits' 'The landing numbers' > "$out"
  if cmp -s "$tmp/old" "$out"; then LINE_RV_STATE=listed; else LINE_RV_STATE=renders; fi
  rm -rf "$tmp"
}
# line_reviews_checkout <root> <branch> -> nothing when the branch's checkout can fast-forward a CHANGELOG.md commit,
# else why not (a changed CHANGELOG.md there, or the branch held twice).
line_reviews_checkout() {
  local co rc
  co="$(worktree_checkout_of "$1" "$2")"; rc=$?
  if [ "$rc" -ge 2 ]; then printf '%s is checked out in more than one place (%s)' "$2" "${co// /, }"; return 0; fi
  if [ "$rc" -eq 0 ] && [ -n "$(git -C "$co" status --porcelain -- CHANGELOG.md 2>/dev/null)" ]; then
    printf 'CHANGELOG.md is changed in %s, the checkout holding %s: commit or restore it' "$co" "$2"
  fi
}
# line_reviews_commit <root> <parent> <file> <message> -> LINE_RV_COMMIT, <file> as CHANGELOG.md on <parent>, made in
# the object store alone; rc 1 with LINE_RV_SAID
LINE_RV_COMMIT=""
line_reviews_commit() {
  local root="$1" tip="$2" f="$3" tmp mode blob tree c
  LINE_RV_COMMIT=""
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/line-reviews-commit.XXXXXX")" || { LINE_RV_SAID="no temporary directory"; return 1; }
  mode="$(git -C "$root" ls-tree "$tip" CHANGELOG.md 2>/dev/null | awk '{ print $1 }')"
  if blob="$(git -C "$root" hash-object -w --path CHANGELOG.md "$f" 2>&1)" \
     && GIT_INDEX_FILE="$tmp/index" git -C "$root" read-tree "$tip" >/dev/null 2>&1 \
     && GIT_INDEX_FILE="$tmp/index" git -C "$root" update-index --cacheinfo "${mode:-100644},${blob},CHANGELOG.md" >/dev/null 2>&1 \
     && tree="$(GIT_INDEX_FILE="$tmp/index" git -C "$root" write-tree 2>&1)" \
     && c="$(git -C "$root" commit-tree "$tree" -p "$tip" -m "$4" 2>&1)"; then
    rm -rf "$tmp"; LINE_RV_COMMIT="$c"; return 0
  fi
  rm -rf "$tmp"
  LINE_RV_SAID="the commit on ${tip:0:12} cannot be made: ${c:-${tree:-${blob:-git refused}}}"
  return 1
}
# line_reviews_move <root> <branch> <commit> <old> <reflog words> -> the branch at <commit>: a fast-forward in its
# checkout, so it is never left behind, else the ref moved from <old>; rc 1 when it cannot. Nothing is pushed.
line_reviews_move() {
  local co rc
  co="$(worktree_checkout_of "$1" "$2")"; rc=$?
  case $rc in
    0) GIT_REFLOG_ACTION="$5" git -C "$co" merge --ff-only -q "$3" >/dev/null 2>&1 ;;
    1) git -C "$1" update-ref -m "$5" "refs/heads/$2" "$3" "$4" >/dev/null 2>&1 ;;
    *) return 1 ;;
  esac
}

# THE FIX BORN OF A FAILING REVIEW: at step 8 or 9 the door admits only a row born of a finding of its question's
# newest, failing review; its publish closes the `waive:<q>` ask of each question it answers that no longer fails. A
# judge that cannot answer admits and closes nothing.
_line_born_records() {  # <plan> <row> -> each review record the row's born marker names, once each
  bionic_need units.sh units_rows || return 1
  units_born_findings "$1" 2>/dev/null | awk -F'\t' -v r="$2" '
    $1 == r { sub(/#[0-9]+$/, "", $3); if (!($3 in s)) { s[$3] = 1; print $3 } }'
}
_line_judged() {  # <plan> -> the judge's lines at the accepted head; 1 when it cannot answer
  local head out rc
  bionic_need proof.sh facts_state || return 1
  head="$(line_head "$1")" && [ -n "$head" ] || return 1
  out="$(facts_state "$1" "$head" 2>/dev/null)"; rc=$?
  [ "$rc" -le 1 ] || return 1
  printf '%s\n' "$out"
}
_line_failing() {  # <judge's lines> <records, one a line> -> the question of each review failing on one of the records
  printf '%s\n' "$1" | LINE_RECS="$2" awk -F'\t' '
    BEGIN { n = split(ENVIRON["LINE_RECS"], a, "\n"); for (i = 1; i <= n; i++) if (a[i] != "") want[a[i]] = 1 }
    $1 == "review" && $5 == "failing" && ($6 in want) && !($2 in s) { s[$2] = 1; print $2 }'
}
line_born_failing() {  # <plan> <root> <tree abs> -> 0 when the tree's row is born of a finding of a failing review
  local row recs judged
  row="$(_wt_proofs_row "$2" "$1" "$3")" && [ -n "$row" ] || return 1
  recs="$(_line_born_records "$1" "$row")" && [ -n "$recs" ] || return 1
  judged="$(_line_judged "$1")" || return 1
  [ -n "$(_line_failing "$judged" "$recs")" ]
}
_line_answered_records() {  # <plan> <row>
  { _line_born_records "$1" "$2"
    _line_landing_moves "$1" | awk -F'\t' -v r="$2" '$2 == r { sub(/#[0-9]+$/, "", $1); print $1 }'
  } | awk 'NF && !s[$0]++'
}
# _line_landing_moves <plan> -> `<record>#<n> TAB <row> TAB <commit>`, each finding's newest fix by a landing; 2 unread
_line_landing_moves() {
  bionic_need reader.sh reader_filter || return 2
  reader_filter "$1" finding lists '$1 == "finding" && line_kv("lrow") != "" { print line_kv("ref") "\t" line_kv("lrow") "\t" line_kv("landing") }'
}
# Closes the waive ask of each covered question of the row's records.
_line_born_close() {  # <plan> <root> <row>
  local recs qs judged q pl
  recs="$(_line_answered_records "$1" "$3")" && [ -n "$recs" ] || return 0
  bionic_need proof.sh _proof_records || return 0
  pl="$(proof_lines "$1")" || return 2
  qs="$(printf '%s\n' "$pl" | LINE_RECS="$recs" awk "$(proof_awk)"'
    BEGIN { n = split(ENVIRON["LINE_RECS"], a, "\n"); for (i = 1; i <= n; i++) if (a[i] != "") want[a[i]] = 1 }
    proof_fields($0) && PROOF_KIND == "review" && PROOF_QUESTION != "" && (PROOF_EVIDENCE in want) \
      && !(PROOF_QUESTION in s) { s[PROOF_QUESTION] = 1; print PROOF_QUESTION }')"
  [ -n "$qs" ] || return 0
  judged="$(_line_judged "$1")" || return 0
  bionic_need owed.sh owed_close || return 0
  for q in $qs; do
    facts_question_covered "$judged" "$q" || continue
    OWED_ROOT="$2" OWED_PLAN="$1" OWED_SID="${LINE_SID:-line}" owed_close "waive:${q}" "landing ${3}" >/dev/null 2>&1
  done
  return 0
}

_line_carried_close() {  # <plan> <root> <row>
  local k
  bionic_need owed.sh owed_answers || return 0
  for k in $(owed_answers "$1" "$2" 2>/dev/null | awk -F'\t' -v ev="$3 lands" 'index($1, "finding:") == 1 && $2 == "carry" && $4 == ev { print $1 }'); do
    OWED_ROOT="$2" OWED_PLAN="$1" OWED_SID="${LINE_SID:-line}" owed_close "$k" "landing ${3}" >/dev/null 2>&1
  done
  return 0
}

# --- the landing's settlement
# THE SETTLEMENT. `line_settle` names in LINE_SETTLED_F each finding carried to the row, and each a registered review
# names at the site of one the row answers; `line_settled` appends its move to fixed (`by=landing landing=<commit>`)
# and closes its asks. A landing marks no matrix status.
#
# A site is carried between two reviews' heads through git's diff of the path: a line inside a changed hunk joins
# nothing, one outside moves by the hunks above it.
_line_site_map() {  # <root> <path> <line> <from head> <to head> -> the line's number at <to head>; 1 when it has none
  [ "$4" = "$5" ] && { printf '%s' "$3"; return 0; }
  git -C "$1" cat-file -e "$4^{commit}" 2>/dev/null && git -C "$1" cat-file -e "$5^{commit}" 2>/dev/null || return 1
  git -C "$1" diff -U0 --no-color "$4" "$5" -- "$2" 2>/dev/null | awk -v L="$3" '
    /^@@ / {
      split($2, o, ","); split($3, w, ",")
      a = substr(o[1], 2) + 0; b = (2 in o) ? o[2] + 0 : 1; d = (2 in w) ? w[2] + 0 : 1
      if (b > 0 && L >= a && L <= a + b - 1) { gone = 1; exit }
      if ((b > 0 && L >= a + b) || (b == 0 && L > a)) off += d - b
    }
    END { if (gone) exit 1; print L + off }'
}
_line_review_sites() {  # <plan> <docs root> -> `<record>#<n> TAB <path> TAB <line> TAB <head>` per finding with a site; 2 unread
  local ev h pl
  bionic_need proof.sh _proof_records || return 0
  pl="$(proof_lines "$1")" || return 2
  for ev in $(printf '%s\n' "$pl" | awk "$(proof_awk)"'
      proof_fields($0) && PROOF_KIND == "review" && PROOF_EVIDENCE != "" && !(PROOF_EVIDENCE in s) { s[PROOF_EVIDENCE] = 1; print PROOF_EVIDENCE }'); do
    [ -f "$2/$ev" ] || continue
    h="$(awk '/^reviewed:[ \t]/ { v = $2; sub(/^.*\.\./, "", v) } END { print v }' "$2/$ev")"
    proof_findings "$2/$ev" 2>/dev/null | awk -F'\t' -v ev="$ev" -v h="$h" '
      $1 ~ /^[0-9]+$/ && $4 ~ /:[0-9]+$/ { p = $4; sub(/:[0-9]+$/, "", p); l = substr($4, length(p) + 2); print ev "#" $1 "\t" p "\t" l "\t" h }'
  done
  # A review with no findings is no failure: under pipefail the loop would answer with its status, read as unread.
  return 0
}
# _line_same_site <root> <answered sites> <moves> -> each finding on stdin at an answered site carried to its head; one
# a person moved to defer or fixed is left, and so is one of a review the state no longer keeps, whose moves went with it.
_line_same_site() {
  local id p l h op ol oh mv
  while IFS='	' read -r id p l h; do
    case $'\n'"$3"$'\n' in *$'\n'"${id%#*}	kept"$'\n'*) ;; *) continue ;; esac
    mv="$(printf '%s\n' "$3" | awk -F'\t' -v i="$id" '$1 == i { print $2; exit }')"
    if [ "$mv" = defer ] || [ "$mv" = fixed ]; then continue; fi
    while IFS='	' read -r op ol oh; do
      [ -n "$op" ] && [ "$op" = "$p" ] || continue
      if [ "$(_line_site_map "$1" "$op" "$ol" "$oh" "$h")" = "$l" ]; then printf '%s\n' "$id"; break; fi
    done <<LINE_OWN_SITES
$2
LINE_OWN_SITES
  done
}
# _line_moves <plan> <row> -> `<record>#<n> TAB <fixed|carried> TAB <row>` per finding the row's landing has still to
# settle; per kept proof `<record> TAB kept`, then `<record>#<n> TAB <defer|fix|fixed>` per finding it moved whole
_line_moves() {
  bionic_need reader.sh reader_filter || return 2
  reader_filter "$1" proof,finding state -v r="$2" '$1 == "task" && line_kv("row") == r { n = split(line_kv("settled"), s, ",")
      for (i = 1; i <= n; i++) { j = match(s[i], /:[a-z]+$/); print substr(s[i], 1, j - 1) "\t" substr(s[i], j + 1) "\t" r } }
    $1 == "proof" && (e = line_kv("evidence")) != "" { print e "\tkept"; n = split(line_kv("moved"), s, ",")
      for (i = 1; i <= n; i++) { split(s[i], f, ":"); print e "#" f[1] "\t" f[2] } }'
}
# line_settle <plan> <row> <commit> <copy> <at> -> 0, LINE_SETTLED_F the settled findings space-separated; 1 unread.
# <copy> is the plan text read for what the row answers.
line_settle() {
  local plan="$1" row="$2" com="$3" copy="$4" at="$5" root docs own sites osites moves id
  LINE_SETTLED_F=""
  root="$(_line_root "$plan")" || return 0
  bionic_need proof.sh _proof_records || return 0
  _proof_roots_load; docs="$(docs_root "$root" 2>/dev/null)"
  moves="$(_line_moves "$plan" "$row")" || return 1
  bionic_need units.sh units_rows >/dev/null 2>&1
  own="$( { units_born_findings "$copy" 2>/dev/null | awk -F'\t' -v r="$row" '$1 == r { print $3 }'
            printf '%s\n' "$moves" | awk -F'\t' -v r="$row" '($2 == "fixed" || $2 == "carried") && $3 == r { print $1 }'; } | awk 'NF && !s[$0]++')"
  if [ -n "$own" ] && [ -n "$docs" ]; then
    sites="$(_line_review_sites "$copy" "$docs")" || return 1
    osites="$(printf '%s\n' "$sites" | LINE_OWN="$own" awk -F'\t' '
      BEGIN { n = split(ENVIRON["LINE_OWN"], a, "\n"); for (i = 1; i <= n; i++) own[a[i]] = 1 }
      ($1 in own) { print $2 "\t" $3 "\t" $4 }')"
    LINE_SETTLED_F="$(
      printf '%s\n' "$moves" | awk -F'\t' -v r="$row" '$2 == "carried" && $3 == r { print $1 }'
      printf '%s\n' "$sites" | LINE_OWN="$own" awk -F'\t' '
        BEGIN { n = split(ENVIRON["LINE_OWN"], a, "\n"); for (i = 1; i <= n; i++) own[a[i]] = 1 }
        $1 != "" && !($1 in own)' | _line_same_site "$root" "$osites" "$moves"
    )"
    LINE_SETTLED_F="$(printf '%s\n' "$LINE_SETTLED_F" | awk 'NF && !s[$0]++' | tr '\n' ' ')"
  fi
  LINE_SETTLED_F="${LINE_SETTLED_F% }"
  return 0
}
# line_settled <plan> <root> <row> <commit> -> each of LINE_SETTLED_F moved to fixed and its asks closed; 1 when the
# asks library cannot be loaded, so the caller says so.
line_settled() {
  local plan="$1" root="$2" row="$3" com="$4" id k
  for id in $LINE_SETTLED_F; do
    proof_finding_event "$plan" "ref=$id" to=fixed "row=$row" by=landing "landing=$com" \
      || printf 'line: the landing of %s settled %s, and %s\n' "$row" "$id" "$(bionic_unwritten "its move to fixed, in the run log,")" >&2
  done
  if [ -n "$LINE_SETTLED_F" ]; then
    bionic_need owed.sh owed_close || return 1
    for id in $LINE_SETTLED_F; do
      k="$(finding_owed_key "$id")"
      OWED_ROOT="$root" OWED_PLAN="$plan" OWED_SID="${LINE_SID:-line}" owed_close "$k" "landing ${row}" >/dev/null 2>&1
      OWED_ROOT="$root" OWED_PLAN="$plan" OWED_SID="${LINE_SID:-line}" owed_close "carry:${k#finding:}" "landing ${row}" >/dev/null 2>&1
    done
  fi
  _line_carried_close "$plan" "$root" "$row"
  return 0
}
line_settled_by() {
  [ "$2" = findings ] && _line_landing_moves "$1" | awk -F'\t' -v id="$3" '$1 == id { l = $2 " " $3 } END { if (l == "") exit 1; print l }'
}

# The numbers commit on the candidate, the tip, checked over <base>..<tip>; _LINE_JUDGED=<base>:<candidate>:<tip>.
_LINE_JUDGED=""
_line_judge() {  # <plan> <rec> <root> <row> <base> <candidate> <writer tree> <writer branch> <onto> -> 0 · 2
  _LINE_JUDGED=""
  if ! _line_numbers "$1" "$2" "$3" "$4" "$6"; then
    _wt_refuse "numbers-unrendered row=${4} candidate=${6} — the release numbers cannot be rendered for this landing past the release, so nothing is published: $(printf '%s\n' "$LINE_NUMBERS_SAID" | awk 'NF { printf "%s%s", s, $0; s = " · " }'); make release-note render for the plan at the candidate, then land again"
    return 2
  fi
  _wt_release_check "$3" "$1" "$5" "${LINE_NUMBERS:-$6}" "$7" "$8" "$9" "$4" || return 2
  _LINE_JUDGED="${5}:${6}:${LINE_NUMBERS:-$6}" _LINE_OVER="$WT_CHECK_OUT"
}

line_publish() {  # <plan> <row> -> 0 published · 3 rebuild · 4 held · 5 moved · 6 guard · 2 refused · 75 lock
  local plan="${1:-}" row="${2:-}" rec root lk head branch ent
  local name com present base cand out sui car cbase cat br tr co rc run moved at tip judged="" chg="" shape er
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" && branch="$(_line_branch "$plan")" \
    || { _wt_refuse "line-unreadable plan=${plan:-<none>}"; return 2; }
  # 0. The plan in shape as it stands on disk (else 2).
  if bionic_need plan-read.sh plan_shape_faults && shape="$(plan_shape_faults "$plan")"; then
    shape="${shape//$'\t'/: }"
    _wt_refuse "plan-out-of-shape row=${row} plan=${plan} — the plan breaks the rules its write is held to, so nothing is published: ${shape//$'\n'/ · }; repair each part named, then say ready again"
    return 2
  fi
  # 0b. No place left open since ready (else 2).
  shape="$(line_open_places "$plan" "$row" "$rec")"
  [ -z "$shape" ] || { _wt_refuse "$(_line_open_words "$row" "$shape" "$rec")"; return 2; }
  lk="$(_line_lock_dir "$rec")"
  mkdir -p "${rec%/*}" 2>/dev/null
  _line_lock_take "$lk" "$row" || return $?
  head="$(line_head "$plan")"
  ent="$(_line_entries "$rec" "$head")"
  er="$(printf '%s\n' "$ent" | awk -F'\t' -v r="$row" '$1 == r { print; exit }')"
  IFS=$'\t' read -r _ name com present base cand out sui car cbase cat br tr <<< "$er"
  # 1. On the head, or built again on it (else 3).
  _line_restand "$plan" "$rec" "$root" "$lk" "$head" "$row" "$er" || return $?
  cand="$LINE_CAND"
  # 2. The .bionic guard, naming the writer's tree, never the landing tree; the row returned (else 6).
  _line_guard "$plan" "$row" "$root" "$head" "$cand" "$tr" "$br" "$branch" "$lk" || return $?
  # 3. No live run in the branch's checkout (else 4).
  co="$(worktree_checkout_of "$root" "$branch")"; rc=$?
  case $rc in
    0) : ;;
    1) co="" ;;
    *) _line_lock_drop "$lk"; _wt_refuse "onto-ambiguous branch=${branch} checkouts=${co// /,}"; return 2 ;;
  esac
  if [ -n "$co" ] && run="$(_line_live_run "$root" "$co")"; then
    _line_lock_drop "$lk"; printf 'HELD %s — %s\n' "$row" "$run"; return 4
  fi
  # 4. No checkout moved since the run began (else 5).
  if moved="$(_line_moved "$root" "$co" "$cat")"; then
    _line_lock_drop "$lk"; printf 'MOVED %s\n' "$moved"; return 5
  fi
  # 5. The judgment, reused when over this head and candidate (else 2).
  tip="${_LINE_JUDGED:-}"
  [ "${tip%:*}" = "$head:$cand" ] || _line_judge "$plan" "$rec" "$root" "$row" "$head" "$cand" "$tr" "$br" "$branch" \
    || { _line_lock_drop "$lk"; return 2; }
  tip="${_LINE_JUDGED##*:}"; LINE_NUMBERS=""; [ "$tip" = "$cand" ] || LINE_NUMBERS="$tip"
  # 6. A declared red's debt, before the fast-forward (else 2).
  at="$(_line_now)"
  _line_debt_write "$rec" "$row" "$com" "$cand" "$br" "$at" || { _line_lock_drop "$lk"; return 2; }
  # 7. The fast-forward.
  _line_pause "$row"
  if [ -n "$co" ]; then
    GIT_REFLOG_ACTION="line: publish ${row}" git -C "$co" merge --ff-only -q "$tip" >/dev/null 2>&1; rc=$?
  else
    git -C "$root" update-ref -m "line: publish ${row}" "refs/heads/${branch}" "$tip" "$head" >/dev/null 2>&1; rc=$?
  fi
  if [ "$rc" -ne 0 ]; then
    # The debt of a publish that did not happen is voided; an unwritten void leaves it standing, said.
    if [ -n "$LINE_DEBT_ID" ] && ! _wt_debt_void "$rec" "$LINE_DEBT_ID" "$br" publish-failed; then
      _line_lock_drop "$lk"
      _wt_refuse "publish-failed row=${row} branch=${branch} candidate=${cand} checkout=${co:-<none>} debt=unvoided path=${rec} — the fast-forward failed after the debt for ${LINE_DEBT_SUITE} was written and not voided (its void's append answered proofs=unwritten: ${_WT_PROOFS_SAW:-the append failed}), so the run owes it: a green run of ${LINE_DEBT_SUITE} after now covers it like any other; say ready again once the fast-forward can be made"
      return 2
    fi
    _line_lock_drop "$lk"
    _wt_refuse "publish-failed row=${row} branch=${branch} candidate=${cand} checkout=${co:-<none>} — the fast-forward did not go through and nothing is published; say ready again"
    return 2
  fi
  _wt_overruns "$root" "$plan" "$row" within "${_LINE_OVER:-}"
  # 8. The `published` event. A hand landing names the release base that judged it and the check's files it changes.
  if [ "$LINE_KIND" = hand ] && [ -n "${WT_CHECK_JUDGE:-}" ]; then
    judged="${WT_CHECK_JUDGE:0:12}"; chg="$(_wt_check_judge "$root" "$head" "$cand" 2>/dev/null)" || chg=""
  fi
  line_published_event "$plan" "row=${row}" "commit=${cand}" "kind=${LINE_KIND}" "by=${LINE_BY}" \
    ${LINE_NOTE[@]+"${LINE_NOTE[@]}"} "why=${LINE_WHY}" \
    ${LINE_NUMBERS:+"numbers=${LINE_NUMBERS}"} "branch=${br}" "head=${com}" ${judged:+"judged-by=${judged}"} ${chg:+"changed-here=${chg}"} \
    "suites=${sui:-none}" ${LINE_COMMAND_RC:+"command=${LINE_COMMAND_RC}"} ${LINE_COMMAND_LOG:+"command-log=${LINE_COMMAND_LOG}"} >/dev/null
  worktree_budget_close "$root" "$plan" "$row" landed
  [ -z "$LINE_DEBT_ID" ] \
    || printf 'DEBT %s %s — published red on the declared suite; the run owes a green run of %s (debt %s in %s)\n' \
         "$row" "$LINE_DEBT_SUITE" "$LINE_DEBT_SUITE" "$LINE_DEBT_ID" "$(line_log "$plan")"
  _line_cover "$plan" "$row" "$root" "$head" "$cand"
  # 9. The findings it settles; the row reads landed already, so a failure is told and the publish stands.
  line_landing_writes "$plan" "$row" "$cand" "$at" \
    || printf 'UNSETTLED %s — published %s; the findings it settles are not moved or their asks not closed\n' "$row" "$cand"
  # 10. The roster mark.
  _line_roster_mark "$plan" "$root" "$row" "$cand" "$at"
  _line_lock_drop "$lk"
  # 11. The reviews the row answers, outside the lock: no publish waits on the judge.
  _line_born_close "$plan" "$root" "$row"
  # 12. The whole suite follows the version just published (lib/follow.sh); a start that fails is the tick's to make.
  ! bionic_need follow.sh follow_ensure || follow_ensure "$plan" >/dev/null 2>&1 || :
  LINE_PUBLISHED="$cand"; LINE_PUBLISHED_SUITES="${sui:-none}"; LINE_CHECKOUT="$co"
  return 0
}

# A withdrawal is the row's return, under the publish lock, so no later publish finds its entry.
line_withdraw() {  # <plan> <row> <key=value>... -> 0 · 1 landed already · 3 no entry · 2 unwritten · 75 lock
  local plan="$1" row="$2" rec lk rc=3
  shift 2
  rec="$(line_record "$plan")" || return 2
  lk="$(_line_lock_dir "$rec")"; mkdir -p "${rec%/*}" 2>/dev/null
  _line_lock_take "$lk" "$row" >/dev/null || return 75
  if [ -n "$(_line_check_entry "$rec" "$row")" ]; then
    line_returned_event "$plan" "row=$row" why=withdrawn "$@" >/dev/null && rc=0 || rc=2
  elif [ "$(reader_kinds "$rec" returned,published -v r="$row" 'line_kv("row") == r { e = line_ev() } END { print e }')" = published ]; then
    rc=1
  fi
  _line_lock_drop "$lk"
  return "$rc"
}
line_first_put() {  # <plan> <row> <words> <key=value>... -> 0 · 3 no entry · 2 unwritten
  local rec
  rec="$(line_record "$1")" || return 2
  [ -n "$(_line_check_entry "$rec" "$2")" ] || return 3
  line_hand_event "$1" first "$3" "row=$2" "${@:4}" >/dev/null 2>&1 || return 2
}
_line_first() {  # <rec> -> the row put first while its entry stays open
  reader_kinds "$1" hand,returned,published '
    line_ev() == "hand" { if (line_kv("what") == "first") f = line_kv("row"); next }
    line_kv("row") == f { f = "" } END { print f }' 2>/dev/null
}
_line_yields() {  # -> 0 while this check's row waits on the live check of the row put first
  local rec f
  [ -n "${_LINE_CHECK_ROW:-}" ] && [ -z "${_LINE_WHOLE:-}" ] && rec="$(line_record "$_LINE_CHECK_PLAN")" || return 1
  f="$(_line_first "$rec")"
  [ -n "$f" ] && [ "$f" != "$_LINE_CHECK_ROW" ] && _line_held_live "$(_line_check_lock "$rec" "$f")"
}

# --- the landing's writes
# line_landing_writes <plan> <row> <commit> <at> -> 0 settled or nothing to settle; 1 unread, or an ask not closed.
# Nothing is written to the plan.
line_landing_writes() {
  local plan="$1" row="$2" com="$3" at="$4" root
  LINE_SETTLED_F=""
  _line_plan_agent "$plan" "$row" >/dev/null || return 0
  root="$(_line_root "$plan")" && bionic_need proof.sh _proof_records || return 1
  line_settle "$plan" "$row" "$com" "$plan" "$at" || return 1
  line_settled "$plan" "$root" "$row" "$com"
}

# --- the tree's run
# THE TREE'S RUN comes from the tree's record, so any session lands what it is handed; a session bound to another plan
# is refused, a closed plan admitted only to its own session. line_tree_run sets LINE_RUN_PLAN, LINE_RUN_ONTO,
# LINE_RUN_BY (the spawning session); rc 1 with LINE_RUN_WHY. Needs lib/run.sh.
_line_same_file() {  # <path> <path> -> 0 when both name one file, spelled alike or through links
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  [ "$1" = "$2" ] && return 0
  [ "$(cd "${1%/*}" 2>/dev/null && pwd -P)/${1##*/}" = "$(cd "${2%/*}" 2>/dev/null && pwd -P)/${2##*/}" ]
}
line_tree_run() {  # <tree> <root> <sid>
  local tree="${1:-}" root="${2:-}" sid="${3:-}" rec tp sp="" verdict st
  LINE_RUN_PLAN=""; LINE_RUN_ONTO=""; LINE_RUN_BY=""; LINE_RUN_WHY=""
  rec="$(worktree_tree_record "$tree" 2>/dev/null)" || rec=""
  tp="$(_wt_field "$rec" plan)"
  case "$tp" in
    /*) : ;;
    *) LINE_RUN_ONTO="$(session_working_branch "$root" "$sid")" \
         || { LINE_RUN_WHY="${LINE_RUN_ONTO:-no-bound-plan}"; LINE_RUN_ONTO=""; return 1; }
       LINE_RUN_PLAN="$(session_plan "$root" "$sid")" || { LINE_RUN_WHY="no-bound-plan sid=${sid}"; return 1; }
       return 0 ;;
  esac
  LINE_RUN_BY="$(_wt_field "$rec" spawned-by)"
  verdict="$(session_run "$root" "$sid")"
  case "$verdict" in bound-*) sp="${verdict#* }" ;; esac
  if [ -n "$sp" ] && ! _line_same_file "$sp" "$tp"; then
    LINE_RUN_WHY="plan-mismatch tree-plan=${tp} session-plan=${sp} — the tree belongs to another run than this session's; land it from a session bound to its plan"
    return 1
  fi
  run_open "$tp"; st=$?
  case "$st" in
    0) : ;;
    3) LINE_RUN_WHY="bound-unreadable plan=${tp}"; return 1 ;;
    *) case "$verdict" in
         bound-closed\ *) : ;;
         *) LINE_RUN_WHY="plan-closed plan=${tp} — the tree's run is closed; only the session bound to it lands its last rows"; return 1 ;;
       esac ;;
  esac
  LINE_RUN_ONTO="$(plan_working_branch "$tp")"
  [ -n "$LINE_RUN_ONTO" ] || { LINE_RUN_WHY="$(run_no_branch_why "$tp")"; return 1; }
  LINE_RUN_PLAN="$tp"
}
# A landing runs under a session bound to the tree's plan: the roster mark is that session's.
_line_bound_to() {  # <root> <sid> <plan> -> 0 when <sid>'s binding names <plan>
  local p
  [ -n "${2:-}" ] && p="$(session_plan "$1" "$2")" && _line_same_file "$p" "$3"
}

_line_unwritable() {  # <record> <branch> [<again>] -> the refusal of an unwritable log
  local t=""
  [ -z "${3:-}" ] || t=" — $(bionic_unwritten "the run's log"), so nothing is published; make it writable, $3"
  _wt_refuse "record-unwritable why=proofs-unwritable path=${1} branch=${2}${t}"
}

# --- the hand landing
# `land <tree> --by-hand --reason '<why>'`: the row enters the line, its candidate is built and linted, no suite runs,
# and it publishes; its carrier is this call's subshell. The writer's suites, the commit the row's head holds that they
# were green at, and its log: all three or none.
line_land_by_hand() {  # <tree> <root> <sid> <why> [<suites> <green-at> <log> [person]] -> LANDED | REFUSED
  local target="${1:-}" root="${2:-}" sid="${3:-}" why="${4:-}" suites="${5:-}" at="${6:-}" log="${7:-}" person="${8:-}" onto plan s
  [ -n "$why" ] || { _wt_refuse "no-reason path=${target:-<none>} — a hand landing says why: land <tree> --by-hand --reason '<why>'"; return 2; }
  case "$why" in *'|'*|*$'\n'*|*$'\r'*) _wt_refuse "reason-unwritable path=${target:-<none>} — the reason holds a | or a line break; say it on one line without |"; return 2 ;; esac
  if [ -n "${suites}${at}${log}" ]; then
    { [ -n "$suites" ] && [ -n "$at" ] && [ -n "$log" ]; } || {
      _wt_refuse "verdicts-incomplete path=${target:-<none>} — the writer's verdicts are its suites, the commit they were green at and its log: --suites <a,b> --green-at <commit> --log <path>, all three or none"; return 2; }
    suites="$(_line_suites "$suites")" && [ "$suites" != none ] || {
      _wt_refuse "suites-unreadable path=${target:-<none>} suites=${5} — name suites bare or by path"; return 2; }
    case "$log" in *'|'*|*$'\n'*|*$'\r'*) _wt_refuse "log-unwritable path=${target:-<none>} — the log path holds a | or a line break"; return 2 ;; esac
  fi
  [ -n "$sid" ] || { _wt_refuse "no-session path=${target:-<none>}"; return 2; }
  bionic_need run.sh plan_working_branch || { _wt_refuse "run-library-unloadable path=${_LINE_LIB_DIR}/run.sh"; return 2; }
  line_tree_run "$target" "$root" "$sid" || { _wt_refuse "$LINE_RUN_WHY"; return 2; }
  onto="$LINE_RUN_ONTO"; plan="$LINE_RUN_PLAN"
  for s in "$sid" "$LINE_RUN_BY"; do _line_bound_to "$root" "$s" "$plan" && break; s=""; done
  [ -n "$s" ] || { _wt_refuse "no-bound-session plan=${plan} path=${target:-<none>} — no session bound to the tree's plan, so $(bionic_unwritten "its row"); bind this session to it (session-poker.sh bind ${plan}), land again"; return 2; }
  ( _line_hand "$target" "$onto" "$plan" "$s" "$why" "$suites" "$at" "$log" "$person" )
}
_line_hand_by() {  # <root> <plan> <person|empty> -> LINE_BY: git's, on person with their latest message; 2 refused
  if [ -n "$3" ]; then
    bionic_need said.sh said_note || { _wt_refuse "unloaded — $(bionic_unloaded "lib/said.sh")"; return 2; }
    said_note "$2" "$1"
    LINE_NOTE=("${SAID_NOTE[@]}" "undo=a row that reverts it")
  elif [ "${CLAUDECODE:-}" = 1 ]; then
    bionic_need session.sh session_id && LINE_NOTE=("session=$(session_id 2>/dev/null)") || LINE_NOTE=("session=-")
    LINE_BY=orchestrator; return 0
  fi
  if bionic_need said.sh person_name && person_name "$1"; then LINE_BY="$PERSON_NAME"; else LINE_BY=-; fi
}
# Both precede the publish: the judge reads the ready, `_line_born_close` the verdicts. LINE_ME is the carrier.
_line_hand_ready() {  # <plan> <row> <commit> <branch> <tree> -> 0 written
  _line_me
  line_ready_event "$1" "row=$2" "name=-" "commit=$3" "branch=$4" "tree=$5" debt=- "carrier=${LINE_ME}"
}
_line_hand_verdicts() {  # <plan> <row> <green-at> <suites> <log> -> 0 a green per suite; 1, LINE_UNWRITTEN the suite
  local s
  LINE_UNWRITTEN=""
  for s in $(printf '%s\n' "$4" | tr ',' ' '); do
    LINE_WIDTH=- _line_verdict_put "$1" "$2" "$3" "$s" green "$5" >/dev/null || { LINE_UNWRITTEN="$s"; return 1; }
  done
}
_line_hand() {  # <tree> <onto> <plan> <sid> <why> <suites | empty> <green-at> <log> — the carrier's own subshell
  local target="$1" onto="$2" plan="$3" sid="$4" why="$5" suites="$6" at="$7" vlog="$8" person="${9:-}" wt root branch head acc rec row c lt lb rc i n s g="" lo lc
  _wt_land_checks "$target" "$onto" "$plan" 0 || return 2
  wt="$_WT_ABS"; root="$_WT_ROOT"; branch="$_WT_BRANCH"
  head="$(git -C "$wt" rev-parse --verify -q HEAD 2>/dev/null)"
  if [ -n "$suites" ]; then
    g="$(git -C "$wt" rev-parse --verify -q "${at}^{commit}" 2>/dev/null)" && git -C "$wt" merge-base --is-ancestor "$g" "$head" 2>/dev/null \
      || { _wt_refuse "green-at-not-in-row green-at=${at} branch=${branch} — the commit the suites were green at is one the row's head holds"; return 2; }
  fi
  acc="$(git -C "$root" rev-parse --verify -q "refs/heads/${onto}" 2>/dev/null)"
  c="$(_wt_bionic_committed "$root" "$acc" "$head")" && {
    c="${c%/}"; _wt_refuse_bionic "$wt" "$branch" "$onto" "${c%% *}" "${c#* }" "$(_wt_bionic_kind "$root" "$acc")"; return 2
  }
  rec="$(line_record "$plan")" && _wt_proofs_prove "$rec" || {
    _line_unwritable "$rec" "$branch" "land again"; return 2
  }
  row="$(_wt_proofs_row "$root" "$plan" "$wt")" || row="$branch"
  case "$row" in *'|'*) _wt_refuse "row-unwritable branch=${branch}"; return 2 ;; esac
  _line_goal_verdicts "$plan" "$row" || return 2
  _line_hand_by "$root" "$plan" "$person" || return 2
  _line_hand_ready "$plan" "$row" "$head" "$branch" "$wt" >/dev/null || { _line_unwritable "$rec" "$branch"; return 2; }
  if [ -n "$suites" ]; then
    _line_hand_verdicts "$plan" "$row" "$g" "$suites" "$vlog" \
      || { _wt_refuse "verdicts-unwritten row=${row} path=${rec} — the verdict for ${LINE_UNWRITTEN} at ${g} is not recorded, so nothing is published; make the record writable, land again"; return 2; }
  fi
  LINE_KIND=hand; LINE_WHY="$why"; LINE_SID="$sid"
  n="${BIONIC_LINE_HAND_WAIT:-900}"; case "$n" in ''|*[!0-9]*) n=900 ;; esac
  lt=""; lb=""; i=0; rc=3
  while [ "$rc" = 3 ]; do
    local base
    acc="$(line_head "$plan")"
    base="$(_line_entries "$rec" "$acc" | awk -F'\t' -v r="$row" -v h="$acc" '$1 == r { print h; exit }')"
    if [ -z "$base" ]; then
      _wt_refuse "not-in-line branch=${branch} — the row left the line before its publish (git log ${onto})"; rc=2; break
    fi
    if [ "$base" != "$lb" ]; then
      [ -n "$lt" ] || lt="$(landing_tree_take "$root")" || { _wt_refuse "landing-tree-unavailable root=${root}"; rc=2; break; }
      if ! c="$(line_build "$lt" "$base" "$head" "$branch")"; then
        line_returned_event "$plan" "row=${row}" why=conflict "detail=${c:-?}" >/dev/null
        _wt_refuse "conflict branch=${branch} onto=${onto} files=${c:-<unreadable>} — the row does not merge onto what is ahead of it; merge ${onto} into the tree, land again"; rc=2; break
      fi
      lo="$(_line_lint_all "$root" "$lt" "$base" "$c" "$rec")"; lc=$?
      case $lc in
        0) ;;
        1) line_returned_event "$plan" "row=${row}" why=lint "detail=$(printf '%s\n' "$lo" | head -1)" >/dev/null
           printf '%s\n' "$lo" | while IFS= read -r s; do printf 'LINT %s %s\n' "$row" "$s"; done
           _wt_refuse "lint branch=${branch} — a line the row adds is refused by a lint, each named on a LINT line above; fix it there, land again"; rc=2; break ;;
        *) _wt_refuse "lint-unreadable row=${row} — ${lo:-the lint printed nothing}"; rc=2; break ;;
      esac
      _line_stale_say "$plan" "$row" "$root" "$base" "$c"; lc=$?
      if [ "$lc" != 0 ]; then
        [ "$lc" != 1 ] || _wt_refuse "stale branch=${branch} — the row deletes what the test of a criterion cites; restate the criterion or have it waived, land again"
        rc=2; break
      fi
      _line_command "$plan" "$root" "$row" "$lt" "$base" "$c"; lc=$?
      if [ "$lc" != 0 ]; then
        [ "$lc" != 1 ] || _wt_refuse "command branch=${branch} — the landing command failed on the candidate, as the line above says; fix it, land again"
        rc=2; break
      fi
      # A later candidate follows a publish that asked for it, in this shell, its cause set.
      [ -n "$lb" ] || _line_cause_put first
      line_candidate_event "$plan" "row=${row}" "base=${base}" "commit=${c}" "tree=${lt}" ${suites:+"suites=${suites}"} \
        "cause=${LINE_CAUSE}" ${LINE_CAUSE_AT:+"$LINE_CAUSE_AT"} >/dev/null
      lb="$base"
    fi
    line_publish "$plan" "$row"; rc=$?
    [ "$rc" = 3 ] || break
    i=$((i + 1)); [ "$i" -le $((n * 5)) ] || { _wt_refuse "line-wait branch=${branch} — its publish asked for a rebuild for ${n} s; land again"; rc=2; break; }
    sleep 0.2
  done
  [ -z "$lt" ] || landing_tree_free "$lt"
  [ "$rc" = 0 ] || return 2
  [ -z "$suites" ] || printf 'verdicts: %s green at %s, from %s\n' "$suites" "$g" "$vlog"
  _wt_hand_remove "$wt" "$root" "$branch" "$onto" "${LINE_CHECKOUT:-<none>}" "$LINE_PUBLISHED" "$rec" || return $?
  [ -z "$LINE_MARKED" ] || _line_owed "$rec" "$root" "$row" "$LINE_PUBLISHED" "$LINE_MARKED" "$LINE_PUBLISHED_SUITES" "${LINE_COMMAND_RC:--}"
}

# --- the carrier
# `ready`: the tree is judged once, `ready` appended, and the row's check carries it; only the candidate's own
# run decides.
LINE_POLL="${BIONIC_LINE_POLL:-1}"
case "$LINE_POLL" in ''|.|*.*.*|*[!0-9.]*) LINE_POLL=1 ;; esac   # seconds, whole or decimal

_line_plan_agent() {  # <plan> <row> -> the plan row's agent cell
  local rec
  bionic_need units.sh units_rows || return 1
  while IFS= read -r rec; do
    [ "$(units_field "$rec" id)" = "$2" ] || continue
    units_field "$rec" agent; return 0
  done <<EOF
$(units_rows "$1" 2>/dev/null)
EOF
  return 1
}
_line_suites() {  # <list> -> `a.test.sh,d/b.test.sh` | none; 1 when a name is not a suite
  case "$1" in none|none[[:space:]]*) printf 'none\n'; return 0 ;; esac
  printf '%s\n' "$1" | tr ', \t' '\n\n\n' | awk "$BIONIC_SUITE_NAME_AWK"'
    NF { t = suite_name($0); if (t == "") { bad = 1; exit }
         if (index("," o ",", "," t ",") == 0) o = o (o == "" ? "" : ",") t }
    END { if (bad || o == "") exit 1; print o }'
}
# One key for the bar and booked.sh's history: 40 readable characters and the whole text's checksum.
line_cmd_key() {  # <command text> -> `<first 40 characters>#<cksum>`
  local c="${1:-}" ck sp="|"$'\n\r\t'
  c="${c//[$sp]/ }"
  ck="$(printf '%s' "$c" | cksum)"
  printf '%s#%s' "${c:0:40}" "${ck%% *}"
}
_line_gate_key() { printf '%s' "${1##*/}"; }  # <suite> -> its gate key, its file name
# THE ROW'S WRITER. The launch line is the roster's row by `row=`, else by the agent cell as `name=`; it holds the debt
# (`lands_red=`). The suites come off the row the budget wall picks for the agent's latest id, else the launch line.
# The writer is that row's name, else the launch line's, else the agent cell, so a run adopted after a clear is marked
# too. Sets LINE_LAUNCH, LINE_NOW (either may be empty) and LINE_WRITER; 1 when there is no name.
line_row_writer() {  # <roster> <plan> <row> [<agent>]
  local roster="${1:-}" agent="${4-}" have=$# n
  LINE_LAUNCH=""; LINE_NOW=""; LINE_WRITER=""
  LINE_LAUNCH="$(_wt_launch_row "$roster" row "${3:-}")" || {
    [ "$have" -ge 4 ] || { agent="$(_line_plan_agent "${2:-}" "${3:-}")" || agent=""; have=4; }
    LINE_LAUNCH="$(_wt_launch_row "$roster" name "$agent")" || LINE_LAUNCH=""
  }
  LINE_WRITER="${LINE_LAUNCH:+$(_wt_field "$LINE_LAUNCH" name)}"
  if [ -z "$LINE_WRITER" ]; then
    [ "$have" -ge 4 ] || agent="$(_line_plan_agent "${2:-}" "${3:-}")" || agent=""
    LINE_WRITER="$agent"
  fi
  LINE_NOW="$(_line_current_row "$roster" "$LINE_WRITER")" || LINE_NOW="$LINE_LAUNCH"
  n="${LINE_NOW:+$(_wt_field "$LINE_NOW" name)}"; [ -z "$n" ] || LINE_WRITER="$n"
  [ -n "$LINE_WRITER" ]
}
_line_current_row() {  # <roster> <name> -> the row the walls read for that agent; 1 when no id is known
  local roster="${1:-}" name="${2:-}" id
  { [ -n "$name" ] && [ -f "$roster" ] && [ ! -L "$roster" ]; } || return 1
  bionic_need roster.sh roster_row_for_id || return 1
  id="$(awk -F'|' -v k="|name=${name}|" "$_LINE_FIELDS_AWK"'
    index($0, "roster-state/") != 1 || !index($0 "|", k) { next }
    index($0, "|status=intended|") && !index($0, "|amended=") && !index($0, "|extended=") \
      && !index($0, "|held=") && !index($0, "|adopted_from=") { id = "" }
    (v = line_kv("agent_id")) != "" { id = v }
    END { print id }' "$roster" 2>/dev/null)"
  [ -n "$id" ] || return 1
  roster_row_for_id "$roster" "$id"
}

# One short command, so its asks share one fill of the log in a hold; lib/detach.sh scrubs it from the check it starts.
line_ready() {  # <tree> <root> <sid> <within seconds | empty> [<checker>] -> 0 queued · 1 · 2
  local rc held=""
  bionic_need proof.sh proof_hold_begin && proof_hold_begin && held=1
  _line_ready "$@"; rc=$?
  [ -z "$held" ] || proof_hold_end
  return "$rc"
}
_line_ready() {
  local target="${1:-}" root="${2:-}" sid="${3:-}" checker="${5:-}"
  local onto plan wt branch head acc c row roster roster0="" lsid launch now name debt rec
  [ -n "$sid" ] || { _wt_refuse "no-session path=${target:-<none>}"; return 2; }
  bionic_need run.sh plan_working_branch || { _wt_refuse "run-library-unloadable path=${_LINE_LIB_DIR}/run.sh"; return 2; }
  bionic_need gate.sh gate_ask || { _wt_refuse "gate-library-unloadable path=${_LINE_LIB_DIR}/gate.sh"; return 2; }
  line_tree_run "$target" "$root" "$sid" || { _wt_refuse "$LINE_RUN_WHY"; return 2; }
  onto="$LINE_RUN_ONTO"; plan="$LINE_RUN_PLAN"
  git -C "$target" symbolic-ref -q HEAD >/dev/null 2>&1 \
    || { _wt_refuse "detached path=${target:-<none>} — ready lands the row's branch; check it out in the tree, say ready again"; return 2; }
  _wt_land_checks "$target" "$onto" "$plan" 0 || return 2
  wt="$_WT_ABS"; root="$_WT_ROOT"; branch="$_WT_BRANCH"
  head="$(git -C "$wt" rev-parse --verify -q HEAD 2>/dev/null)"
  acc="$(git -C "$root" rev-parse --verify -q "refs/heads/${onto}" 2>/dev/null)"
  row="$(_wt_proofs_row "$root" "$plan" "$wt")" || row="$branch"
  case "$row" in *'|'*) _wt_refuse "row-unwritable branch=${branch}"; return 2 ;; esac
  # The guard, before any landing tree.
  if c="$(_wt_bionic_committed "$root" "$acc" "$head")"; then
    c="${c%/}"
    printf 'GUARD %s %s %s\n' "$row" "$(_wt_cquote "${c#* }")" "${c%% *}"
    _wt_refuse_bionic "$wt" "$branch" "$onto" "${c%% *}" "${c#* }" "$(_wt_bionic_kind "$root" "$acc")"
    return 1
  fi
  c="$(line_unjudged "$plan" "$wt" "$acc")"; c="${c%%$'\n'*}"
  [ -z "$c" ] || { _wt_refuse "unjudged row=${row} — unjudged commit ${c} is in the range: no wall admitted it. $(line_unjudged_fix "$c")"; return 2; }
  _line_goal_verdicts "$plan" "$row" || return 2
  # The asking session's roster first (it holds a row adopted after a clear), then the spawning session's.
  bionic_need roster.sh roster_path
  for lsid in "$sid" "$LINE_RUN_BY"; do
    [ -n "$lsid" ] || continue
    roster="$(roster_path "${root%/}" "$lsid")"
    [ -n "$roster0" ] || roster0="$roster"
    line_row_writer "$roster" "$plan" "$row"
    [ -z "$LINE_NOW" ] || break
  done
  launch="$LINE_LAUNCH"; now="$LINE_NOW"; name="$LINE_WRITER"
  [ -n "$now" ] || { _wt_refuse "no-launch-row row=${row} roster=${roster0} — ready reads the row's writer off the roster row the walls read"; return 2; }
  _line_bound_to "$root" "$lsid" "$plan" || { _wt_refuse "no-bound-session row=${row} plan=${plan} roster=${roster} — the session that holds the row's launch line is not bound to the tree's plan, so $(bionic_unwritten "its row"); bind this session to it (session-poker.sh bind ${plan}), say ready again"; return 2; }
  [ -n "$launch" ] || launch="$now"
  if bionic_need roster.sh roster_row_for_id && c="$(ruling_take_unread "$roster" "$name" ready)" && [ -n "$c" ]; then
    _wt_refuse "ruling-unread row=${row} name=${name} — the orchestrator ruled while you worked; read it below, act on it, say ready again"
    printf '%s\n' "$c"
    return 2
  fi
  # `lands_red=<suite> until <token>`
  debt="$(_wt_field "$launch" lands_red)"; LINE_DEBT_TOKEN=-
  case "$debt" in *' until '?*) LINE_DEBT_TOKEN="${debt#* until }" ;; esac
  debt="${debt%% *}"; case "$debt" in ?*.test.sh) : ;; *) debt=- ;; esac
  case "${name}${debt}" in *'|'*|'') _wt_refuse "row-unwritable branch=${branch}"; return 2 ;; esac
  rec="$(line_record "$plan")" && _wt_proofs_prove "$rec" || {
    _line_unwritable "$rec" "$branch" "say ready again"; return 2
  }
  c="$(line_open_places "$plan" "$row" "$rec")"
  [ -z "$c" ] || { _wt_refuse "$(_line_open_words "$row" "$c" "$rec")"; return 2; }
  bionic_need detach.sh detach_able && detach_able \
    || { _wt_refuse "no-detach row=${row} — the row's check starts detached through perl, which this machine lacks; land ${wt} --by-hand --reason '<why>'"; return 2; }
  # The check starts after the append, so a live one reads the new commit at its next look.
  line_ready_event "$plan" "row=${row}" "name=${name}" "commit=${head}" "branch=${branch}" "tree=${wt}" \
    "debt=${debt}" "sid=${lsid}" "until=${LINE_DEBT_TOKEN}" >/dev/null || { _line_unwritable "$rec" "$branch"; return 2; }
  printf 'QUEUED %s %s — the line carries it from here; its words go to %s\n' "$row" "$head" "$(_line_check_log "$rec" "$row")"
  line_check_ensure "$plan" "$rec" "$row" "$checker" \
    || printf 'check: none started; the watcher'"'"'s pass starts one while the entry is open\n'
  return 0
}
# _line_goal_verdicts <plan> <row> -> 2 refused while a record a goal reads and the row names has no verdict; else 0.
_line_goal_verdicts() {
  local goals cells="" l t g
  bionic_need plan.sh plan_goal_records; bionic_need plan-read.sh plan_read_row
  goals="$(plan_goal_records "$1")"; [ -n "$goals" ] || return 0
  while IFS= read -r l; do case "$l" in files=*|artifact=*) cells="$cells,${l#*=}" ;; esac; done <<< "$(plan_read_row "$1" Tasks id "$2" 2>/dev/null)"
  cells="${cells//[\` ]/},"; cells="${cells//,!/,}"; cells="${cells//,.\//,}"; cells="${cells//,.bionic\/docs\//,}"
  while IFS='	' read -r t g; do
    case "$cells" in *",$g,"*) plan_goal_verdict "${1%/*/*/*}/$g" >/dev/null || {
      _wt_refuse "goal-unverdicted row=${2} record=${g} — the goal '${t}' reads its result from this record; write a flush-left line verdict: reached or verdict: missed, then say ready again"; return 2; } ;; esac
  done <<< "$goals"
  return 0
}
_line_verb() { printf 'bash %s %s' "$(_wt_shquote "${_LINE_LIB_DIR%/lib}/spawn-worktree.sh")" "$1"; }
_line_start() {
  _line_held_live "$1" && return 0
  bionic_need detach.sh detach_start && detach_able || return 1
  mkdir -p "${2%/*}" 2>/dev/null && : >> "$2" || return 1
  detach_start "$2" /bin/bash -c "exec $3"
}
_line_entry_facts() {  # <record> -> `<row> <sid> <debt> <until>` from an open entry's latest ready, `-` for each lacking
  bionic_need reader.sh reader_filter || return 2
  reader_filter "$1" "$LINE_ENTRY_EVENTS" state '
    function dash(x) { return x == "" || o == "" ? "-" : x }
    $1 == "row" && (r = line_kv("row")) != "" { o = line_kv("open")
      printf "%s\t%s\t%s\t%s\n", r, dash(line_kv("sid")), dash(line_kv("debt")), dash(line_kv("until")) }' 2>/dev/null
}
_line_take() {
  _slots_take_one "${1%/*}" "$1" "${LINE_ME%%:*}" "$2" && printf '%s\n' "$LINE_ME" > "$1/holder"
}
# ONE PROCESS RUNS ONE HEAD'S CODE: once a landing changes the tree the check's code was loaded from, it execs itself
# again; the pid and its start stand, so do the check lock and the lease. exec runs no EXIT trap, so the landing trees
# are freed first.
_line_one_head() {  # -> 0 while the code's tree stands; 2 when it cannot start again
  local now
  [ -n "${_LINE_CODE_AT:-}" ] || return 0
  now="$(git -C "$_LINE_LIB_DIR" rev-parse --verify -q "$_LINE_CODE_REF" 2>/dev/null)" || return 0
  [ "$now" != "$_LINE_CODE_AT" ] || return 0
  printf 'restart: the working branch moved this check'"'"'s code %s -> %s; pid %s starts again on it\n' \
    "${_LINE_CODE_AT:0:12}" "${now:0:12}" "${LINE_ME%%:*}"
  [ -z "$_LINE_LT" ] || landing_tree_free "$_LINE_LT"
  [ -z "$_LINE_JT" ] || landing_tree_free "$_LINE_JT"
  _LINE_LT=""; _LINE_JT=""
  [ -z "${_LINE_CHECK_COM:-}" ] || _line_check_state stop restart "row=${_LINE_CHECK_ROW}" "commit=${_LINE_CHECK_COM}"
  _LINE_CHECK_COM=""
  export _LINE_CARRIED="$LINE_ME"
  eval "exec ${_LINE_SELF:-false}"
  _wt_refuse "restart-failed — the branch moved under the check and it could not start again; the watcher's pass starts another"
  return 2
}
_line_resumed() {  # -> 0 when this process is the check `_line_one_head` started again
  local c="${_LINE_CARRIED:-}"
  unset _LINE_CARRIED
  [ -n "$c" ] || return 1
  _line_me
  [ "$c" = "$LINE_ME" ]
}
# THE QUICK-CHECKS SENTENCE, held here alone: a landing that ran no suite and no declared command says it, and the
# tick's LANDED line and the dispatch wall's match of that line read it from here.
line_quick_words() { printf 'on the quick checks alone: its change adds or changes no suite\n'; }
line_landed_on() {  # <suites | none> <command's exit | - | empty> -> `on …`
  local s="${1:-none}" c="${2:--}"
  if [ "$s" = none ]; then
    if [ "$c" = - ]; then line_quick_words; else printf 'on the landing command\n'; fi
  elif [ "$c" = - ]; then printf 'on %s\n' "${s//,/, }"
  else printf 'on %s and the landing command\n' "${s//,/, }"
  fi
}
# The landing closes its row: its assumptions join the run's, its roster row is acked, and <tree> goes when given; an
# unwritten ack leaves `stopped <name>` owed. Its working directory may be the tree it removes.
_line_owed() {  # <rec> <root> <row> <commit> <name> <suites | none> <command's exit | -> [<tree>]
  local why owed="stop $5" on
  on="$(line_landed_on "$6" "$7")"
  why="$(_line_close_assumptions "$1" "$3")" && [ -n "$why" ] && printf '%s\n' "$why"
  if _line_close_ack "$2" "$5"; then [ -z "$LINE_ACKED" ] || printf 'closed: %s — its roster row is acked, reason landed\n' "$5"
  else owed="${owed}, then stopped $5"
  fi
  if [ -n "${8:-}" ]; then
    cd "$2" 2>/dev/null || :
    why="$(worktree_remove_landed "$2" "$8" "$4")"
    case $? in
      0) printf 'removed: %s (its branch stays)\n' "$8" ;;
      2) printf 'tree stands: %s — %s\n' "$8" "$why" ;;
    esac
  fi
  printf 'landed %s %s %s — owed: %s\n' "$3" "$4" "$on" "$owed"
}
# Each `## Assumptions` item of `<row>.md` beside the log goes to `assumptions.md` as `- (<row>): <item>` unless there.
_line_close_assumptions() {  # <rec> <row> -> what it appended
  local d="${1%/*}" l n=0 new=""
  [ -f "$d/$2.md" ] || return 0
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    l="- ($2): $l"
    grep -qxF -- "$l" "$d/assumptions.md" 2>/dev/null && continue
    new="${new}${l}"$'\n'; n=$((n + 1))
  done <<LINE_ASSUME
$(_line_record_items "$d/$2.md" Assumptions)
LINE_ASSUME
  [ "$n" -gt 0 ] || return 0
  printf '%s' "$new" >> "$d/assumptions.md" || return 1
  printf 'assumptions: %s of %s.md appended to %s/assumptions.md\n' "$n" "$2" "$d"
}
# A task's record `<row>.md` beside the log holds sections of `- ` items; an indented line carries its item on.
# Read in the shell alone, so ready starts no program for it.
_line_record_items() {  # <file> <heading> -> each item under `## <heading>`, its carried lines joined, one a line
  local l i="" s=""
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in
      '## '*) [ -z "$i" ] || printf '%s\n' "$i"; i=""; s=""
              l="${l#'## '}"; l="${l%"${l##*[![:space:]]}"}"; [ "$l" != "$2" ] || s=1; continue ;;
    esac
    [ -n "$s" ] || continue
    case "$l" in
      '- '*) [ -z "$i" ] || printf '%s\n' "$i"; i="${l#- }" ;;
      [[:space:]]*[![:space:]]*) [ -z "$i" ] || i="$i ${l#"${l%%[![:space:]]*}"}" ;;
      *) [ -z "$i" ] || printf '%s\n' "$i"; i="" ;;
    esac
  done < "$1"
  [ -z "$i" ] || printf '%s\n' "$i"
}
# A writer lists each place it left open under `## Open` in its record. A place is answered when its item opens
# `fixed:`, or `ruled <id>:` with the id of a ruling the run's log holds; a landing waits on any other, so a question
# the writer could not settle is settled before its change lands.
line_open_places() {  # <plan> <row> [<record>] -> each unanswered item, one a line; a ruled one names the id the log lacks
  local rec="${3:-}" f l id ids="" got=""
  [ -n "$rec" ] || rec="$(line_record "$1")" || return 0
  f="${rec%/*}/$2.md"
  [ -f "$f" ] || return 0
  while IFS= read -r l; do
    case "$l" in
      ''|'fixed:'*) continue ;;
      'ruled '*:*)
        id="${l#ruled }"; id="${id%%:*}"
        if [ -z "$got" ]; then
          got=1
          bionic_need roster.sh _ruling_ones \
            && ids=" $(_ruling_ones "$1" 'line_kv("recorded") != "" { printf "%s ", line_kv("id") }' 2>/dev/null) "
        fi
        case "$ids" in *" $id "*) continue ;; esac
        l="$l — no ruling $id is in the run's log" ;;
    esac
    printf '%s\n' "$l"
  done <<LINE_OPEN
$(_line_record_items "$f" Open)
LINE_OPEN
  return 0
}
_line_open_words() {  # <row> <places, one a line> <record> -> the refusal's words
  printf 'open-place row=%s — places you left open have neither a fix nor a ruling: %s; under ## Open in %s/%s.md begin each item fixed: once it is fixed, or ruled <id>: with the id of the ruling that answers it, then say ready again' \
    "$1" "${2//$'\n'/ · }" "${3%/*}" "$1"
}
_line_close_ack() {  # <root> <name> -> 0 acked (LINE_ACKED=1) or closed already · 1 not written
  local roster
  LINE_ACKED=""
  [ -n "${LINE_SID:-}" ] && bionic_need roster.sh roster_row_for_id || return 1
  roster="$(roster_path "${1%/}" "$LINE_SID")"
  roster_open_names "$roster" "$(roster_ack_ledger "$roster")" "$LINE_SID" | grep -xF -- "$2" >/dev/null || return 0
  ( cd "$1" && CLAUDE_CODE_SESSION_ID="$LINE_SID" \
      bash "$_LINE_LIB_DIR/../../hooks/session-sweeper.sh" ack "$2" --by patrol --reason landed ) >/dev/null 2>&1 || return 1
  LINE_ACKED=1
}
LINE_CAP_COUNTS="rows born of a review or of the orchestrator's own call"
# `rows: <P> planned · <A> added of <F> forecast · <c> of cap <C> counted (<e> exempt)`, then `added: <id> · <cause> ; …`,
# from `units_growth`, the reader the situation report shares; nothing when the rows cannot be read.
_line_growth() {  # <plan>
  local g f cap="" counted=""
  bionic_need units.sh units_growth || return 0
  g="$(units_growth "${1:-}" 2>/dev/null)" && [ -n "$g" ] || return 0
  f="$(units_fix_forecast "${1:-}")" || f=""
  if bionic_need run.sh plan_working_branch && declare -F units_born_counted >/dev/null 2>&1 \
     && cap="$(units_fix_cap "${1:-}")" && [ -n "$cap" ]; then
    counted="$(units_born_counted "$1" 2>/dev/null)" || cap=""
  fi
  printf '%s\n\034\n%s\n' "$g" "$counted" | awk -F'\t' -v f="$f" -v cap="$cap" '
    $0 == "\034" { part = 1; next }
    !part && $2 == "planned" { p++ }
    !part && $2 == "added" { a++; list = list (a > 1 ? " ; " : "") $1 " · " ($3 != "" ? $3 : "no cause recorded") }
    part && $3 == "counted" { c++ } part && $3 == "exempt" { e++ }
    END { printf "rows: %d planned · %d added", p, a
      if (f != "") printf " of %s forecast", f; else printf ", no forecast stated"
      if (cap != "") printf " · %d of cap %s counted (%d exempt)", c, cap, e
      printf "\n"
      if (a) printf "added: %s\n", list }'
}
# `stops: <N> since the plan's approval · target 1`, from lib/owed.sh `owed_stops`.
_line_stops() {
  local at n
  bionic_need owed.sh owed_stops && bionic_need proof.sh proof_facts_at || return 0
  proof_facts_at "$1" && at="$(owed_approved_ready)" && [ -n "$at" ] && n="$(owed_stops "$1" "$2" "$at")" || return 0
  printf "stops: %s since the plan's approval · target 1\n" "${n%%	*}"
}
# A return's last line: the command a person pastes to go on.
_line_run() { printf 'run: %s\n' "$1"; }

# A dead carrier's lease is pruned by the gate.
_line_lease_open() {  # <row> -> 0 leased · 2 gate-unavailable
  local i=0 rc
  while :; do
    gate_landing_open "$_LINE_KEY" "$LINE_ME" >/dev/null 2>&1; rc=$?
    [ "$rc" -eq 1 ] && [ "$i" -lt 3 ] || break   # the gate's lock: asked again, three times
    i=$((i + 1))
  done
  [ "$rc" -eq 0 ] && { _LINE_LEASED=1; return 0; }
  _wt_refuse "gate-unavailable row=${1} — the gate could not open the landing's lease (rc ${rc}), so the line cannot order it"
  return 2
}
_line_carry_end() {  # the carried entry's lease closed and its landing trees freed
  [ -z "${_LINE_LEASED:-}" ] || gate_landing_close "$_LINE_KEY" "$LINE_ME" >/dev/null 2>&1
  [ -z "${_LINE_LT:-}" ] || landing_tree_free "$_LINE_LT"
  [ -z "${_LINE_JT:-}" ] || landing_tree_free "$_LINE_JT"
  _LINE_LEASED=""; _LINE_LT=""; _LINE_JT=""
  return 0
}

# A row's checks over <base>..<candidate>, once per candidate, before any suite. rc 0 passed; 1 returned, its words
# printed; 3 returned and refused; 2 refused.
_line_checks() {  # <plan> <root> <row> <base> <candidate> <again>
  local plan="$1" root="$2" row="$3" cbase="$4" cand="$5" again="$6" c rc s
  # 3a. Every suite's mutation anchors, even of a suite the change leaves unrun.
  c="$(_line_anchors "$root" "$cand")"; rc=$?
  case $rc in
    0) ;;
    1) line_returned_event "$plan" "row=${row}" why=anchor-moved "detail=$(printf '%s\n' "$c" | head -1)" >/dev/null
       _wt_refuse "anchor-moved row=${row} candidate=${cand} — a suite's mutation anchor no longer holds on the candidate; re-anchor it in that suite or restore the text, then say ready again"
       printf '%s\n' "$c"; return 2 ;;
    *) _wt_refuse "anchors-unreadable row=${row} — ${c:-the check printed nothing}"; return 2 ;;
  esac
  # 3b. The lints: a hit returns the row, one LINT line each.
  [ -n "$_LINE_LT" ] || _LINE_LT="$(landing_tree_take "$root")" || { _LINE_LT=""; _wt_refuse "landing-tree-unavailable root=${root}"; return 2; }
  c="$(_line_lint_all "$root" "$_LINE_LT" "$cbase" "$cand" "$(line_record "$plan")")"; rc=$?
  case $rc in
    0) ;;
    1) line_returned_event "$plan" "row=${row}" why=lint "detail=$(printf '%s\n' "$c" | head -1)" >/dev/null
       printf '%s\n' "$c" | while IFS= read -r s; do printf 'LINT %s %s\n' "$row" "$s"; done
       _line_run "$again"; return 1 ;;
    *) _wt_refuse "lint-unreadable row=${row} — ${c:-the lint printed nothing}"; return 2 ;;
  esac
  # 3c. What a criterion's test cites.
  _line_stale_say "$plan" "$row" "$root" "$cbase" "$cand"
  case $? in 0) ;; 1) _line_run "$again"; return 1 ;; *) return 2 ;; esac
  # 3d. The project's declared command.
  _line_command "$plan" "$root" "$row" "$_LINE_LT" "$cbase" "$cand"
  case $? in 0) ;; 1) _line_run "$again"; return 1 ;; *) return 2 ;; esac
}

# THE DECLARED COMMAND: `landing-command:` (lib/roots.sh `landing_command`), the tests a project says its change can
# reach. Both landing paths run it once per candidate, after the lints and outside the publish lock, in a landing tree
# at the candidate, so it judges the landing's own code. It is handed BIONIC_LANDING_BASE, the working head the
# candidate was built on, and BIONIC_LANDING_HEAD, the candidate: that range is this landing's change alone, where the
# row's branch point would sweep in every landing since. It asks the gate as a landing, never as a whole run, and runs
# under that admission with a suite's environment (lib/suite.sh). Its result is LINE_COMMAND_RC and LINE_COMMAND_LOG,
# which the publish records apart from the suites; a non-zero exit returns the row. No setting runs nothing.
LINE_COMMAND_RC=""; LINE_COMMAND_LOG=""
_line_command() {  # <plan> <root> <row> <landing tree> <base> <candidate> -> 0 passed or none · 1 returned, said · 2 refused
  local plan="$1" root="$2" row="$3" t="$4" cbase="$5" cand="$6" cmd rec log id rc c here="$PWD"
  LINE_COMMAND_RC=""; LINE_COMMAND_LOG=""
  bionic_need roots.sh landing_command || { _wt_refuse "roots-library-unloadable path=${_LINE_LIB_DIR}/roots.sh"; return 2; }
  cmd="$(landing_command "$root")"
  [ -n "$cmd" ] || return 0
  bionic_need gate.sh gate_ask_here || { _wt_refuse "gate-library-unloadable path=${_LINE_LIB_DIR}/gate.sh"; return 2; }
  if c="$(_line_order "$root")"; then
    line_returned_event "$plan" "row=${row}" why=order "detail=${c%%$'\n'*}" >/dev/null
    printf 'ORDER %s %s\n' "$row" "${c#*$'\n'}"; return 1
  fi
  rec="$(line_record "$plan")" || { _wt_refuse "line-unreadable plan=${plan}"; return 2; }
  landing_tree_point "$t" "$cand" || { _wt_refuse "landing-tree-unpointable tree=${t} base=${cand}"; return 2; }
  log="$(_line_suite_log "$rec" "$row" command "$cand")"
  printf 'base=%s head=%s\ncommand: %s\n' "$cbase" "$cand" "$cmd" > "$log" \
    || { _wt_refuse "command-log-unwritable row=${row} path=${log}"; return 2; }
  # Asked from the landing tree, in this shell: gate_end reads this shell's `times`, and no publish reads the
  # request as a run in the branch's checkout.
  cd "$t" 2>/dev/null || { _wt_refuse "landing-tree-unreadable tree=${t}"; return 2; }
  BIONIC_GATE_LANDING="${_LINE_KEY:-}" BIONIC_GATE_RECORD="$rec" gate_ask_here line-id landing "$(line_cmd_key "$cmd")"; rc=$?
  id="$GATE_ASK_ID"; cd "$here" 2>/dev/null || :
  [ "$rc" -eq 0 ] || { _wt_refuse "gate-unavailable row=${row} — the gate did not admit the landing command (rc ${rc}); say ready again"; return 2; }
  # The setting splits on blanks, as release-check's and regression-command's do.
  # shellcheck disable=SC2086
  ( _bionic_suite_env "$id" "$t"; set -f
    export BIONIC_LANDING_BASE="$cbase" BIONIC_LANDING_HEAD="$cand"; exec $cmd ) </dev/null >> "$log" 2>&1
  rc=$?
  gate_end "$id" "$rc" >/dev/null 2>&1
  printf 'rc=%s\n' "$rc" >> "$log"
  LINE_COMMAND_RC="$rc"; LINE_COMMAND_LOG="$log"
  [ "$rc" -ne 0 ] || return 0
  line_returned_event "$plan" "row=${row}" why=command "detail=exit ${rc} — ${cmd}" "log=${log}" >/dev/null
  printf 'COMMAND %s exit %s — %s; its log %s\n' "$row" "$rc" "$cmd" "$log"
  return 1
}

_line_order() {  # <root>
  local o w at
  o="$(gate_order "$1" 2>/dev/null)" || return 1
  w="${o#*\"}"; w="${w%\"}"; at="${o#given }"; at="${at%% *}"
  printf 'given %s\nrefused — the user'"'"'s order stands: "%s" (given %s). Nothing was run. Only the user lifts it, in their own words; ask the user.\n' "$at" "$w" "$at"
}

# The tree this process's code stands at, when that code is the root checkout's.
_line_code_mark() {
  local c
  _LINE_CODE_REF=""; _LINE_CODE_AT=""
  c="$(git -C "${_LINE_LIB_DIR%/lib}" rev-parse --show-toplevel --show-prefix 2>/dev/null)"
  case "$c" in "$2"$'\n'?*)
    _LINE_CODE_REF="refs/heads/$(_line_branch "$1"):${c#*$'\n'}"; _LINE_CODE_REF="${_LINE_CODE_REF%/}"
    _LINE_CODE_AT="$(git -C "$2" rev-parse --verify -q "$_LINE_CODE_REF" 2>/dev/null)" ;;
  esac
}
_line_conflict() {
  line_returned_event "$1" "row=${2}" why=conflict "detail=${3:-?}" >/dev/null
  printf 'CONFLICT %s %s\n' "$2" "${3:-?}"; _line_run "git -C $(_wt_shquote "$4") merge $5"
}
_line_red() {
  line_returned_event "$1" "row=${2}" why=red "detail=${4}" "log=${4}" >/dev/null
  printf 'RED %s %s %s\n' "$2" "$3" "$4"; _line_run "tail -n 40 $(_wt_shquote "$4")"
}
# The proof: each suite not yet green at this commit, as many at once as the gate answers, results in the order
# named. A suite already red is judged from its log; one asked twice with no verdict stalls it.
_line_prove_all() {  # <plan> <rec> <root> <row> <cand> <cbase> <base> <suites> <debt> <tree> <again> -> 3 again, 4 restart, 5 red
  local plan="$1" rec="$2" root="$3" row="$4" cand="$5" cbase="$6" s c rr rl ra
  _LINE_REPASS=""
  _line_drain_init
  for s in $(printf '%s\n' "$8" | tr ',' ' '); do
    [ "$s" != none ] || break
    if c="$(_line_proved "$rec" "$s" "$cand" full)"; then
      IFS=$'\t' read -r c rr rl ra <<< "$c"
      [ "$c" = "$cand" ] || LINE_REUSED="$c" _line_verdict_put "$plan" "$row" "$cand" "$s" "$rr" "$rl" "$ra" >/dev/null
      continue
    fi
    c="$(_line_none_logs "$rec" "$row" "$cand" "$s")"
    if [ "$(printf '%s\n' "$c" | awk 'NF { n++ } END { print n + 0 }')" -ge 2 ]; then
      c="$(printf '%s\n' "$c" | awk 'NF { l[++n] = $0 } END { print l[n - 1] "," l[n] }')"
      line_event "$plan" stalled "row=${row}" "logs=${c}" >/dev/null
      # A none is a log with no end line as often as a run that never started: name what was read for.
      printf 'STALLED %s %s — neither log holds the end line ready reads: "%s: <p>/<t> passed, <f> failed"\n' "$row" "$c" "$s"; return 70
    fi
    _line_drain_add "$s"
  done
  if [ "$_LINE_DN" -gt 0 ] && c="$(_line_order "$root")"; then
    line_returned_event "$plan" "row=${row}" why=order "detail=${c%%$'\n'*}" >/dev/null
    printf 'ORDER %s %s\n' "$row" "${c#*$'\n'}"; _line_run "cd $(_wt_shquote "${10}") && ${11}"; return 1
  fi
  if [ "$_LINE_DN" -gt 0 ]; then
    [ -n "$_LINE_LT" ] || _LINE_LT="$(landing_tree_take "$root")" || { _LINE_LT=""; _wt_refuse "landing-tree-unavailable root=${root}"; return 2; }
    # One tree per candidate, pointed once: nothing points it again while a sibling runs on it.
    landing_tree_point "$_LINE_LT" "$cand" || { _wt_refuse "landing-tree-unpointable tree=${_LINE_LT} base=${cand}"; return 2; }
  fi
  while _line_drain_next "$plan" "$rec" "$row" "$cand" "$cbase" "$_LINE_LT"; do
    s="$LINE_SUITE"
    case "$LINE_RESULT" in
      green) _line_verdict_put "$plan" "$row" "$cand" "$s" green "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null
        continue ;;
      replaced) _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"; return 3 ;;
      # No verdict: the siblings end with theirs written, and the pass starts again.
      none) _line_verdict_put "$plan" "$row" "$cand" "$s" none "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null
        _line_drain_stop await "$plan" "$rec" "$row" "$cand" "$cbase"; return 3 ;;
      red) _line_verdict_put "$plan" "$row" "$cand" "$s" red "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null ;;
      judge) : ;;
      conflict|restart) c="$LINE_RESULT"; rl="$LINE_LOG"; _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"
        _line_watched "$plan" "$row" "${10}" "$c" "$rl"; return ;;
      *) _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"
        _wt_refuse "gate-unavailable row=${row} suite=${s} — ${LINE_LOG}"; return 2 ;;
    esac
    # A red is the row's only when new: the declared debt's, or one failing the same at the accepted head, passes.
    c="$LINE_LOG"
    _line_red_owner "$plan" "$rec" "$row" "$cbase" "$s" "$c" "$9" "$cand"
    # A check's new red is the row's only when new again on a second run.
    if [ "$LINE_RED" = row ] && [ -n "${_LINE_CHECK_ROW:-}" ]; then
      _line_once "$plan" "$rec" "$row" "$cand" "$cbase" "$s" "$cand"
      case "$LINE_RESULT" in
        red) _line_red_owner "$plan" "$rec" "$row" "$cbase" "$s" "$LINE_LOG" "$9" "$cand" ;;
        green) LINE_RED=green ;;
        none) _line_drain_stop await "$plan" "$rec" "$row" "$cand" "$cbase"; return 3 ;;
        discarded) LINE_RED=replaced ;;
        *) LINE_RED="$LINE_RESULT" ;;
      esac
    fi
    case "$LINE_RED" in
      declared|standing|green) [ -z "$_LINE_REPASS" ] || return 3 ;;
      replaced) _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"; return 3 ;;
      conflict|restart) rl="$LINE_LOG"; _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"
        _line_watched "$plan" "$row" "${10}" "$LINE_RED" "$rl"; return ;;
      gate) _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"
        _wt_refuse "gate-unavailable row=${row} suite=${s} — ${LINE_LOG}"; return 2 ;;
      *) _line_drain_stop kill "$plan" "$rec" "$row" "$cand" "$cbase"; LINE_SUITE="$s"; LINE_LOG="$c"; return 5 ;;
    esac
  done
  return 0
}
_line_answer() {  # -> 3 ask again, 4 held
  local c
  case $1 in
    0) [ -z "$6" ] || printf '%s\n' "$6"; return 0 ;;
    3|75) [ -z "$6" ] || printf '%s\n' "$6"; return 3 ;;
    4) [ -n "$_LINE_HELD" ] || printf '%s\n' "$6"; _LINE_HELD=1; _line_waiting "$2" held "$6"; return 4 ;;
    6) c="$(_wt_bionic_committed "$3" "$4" "$5")"; c="${c%/}"
       printf 'GUARD %s %s %s\n' "$2" "$(_wt_cquote "${c#* }")" "${c%% *}" ;;
  esac
  printf '%s\n' "$6"
  case $1 in 5|6) return 1 ;; esac
  return 2
}

_line_check_log() { printf '%s/line/%s.check.log' "${1%/*}" "$2"; }
_line_check_lock() { printf '%s/check-%s.lock' "${1%/*}" "$2"; }
line_check_ensure() {
  _line_start "$(_line_check_lock "$2" "$3")" "$(_line_check_log "$2" "$3")" "${4:-$(_line_verb check)} $(_wt_shquote "$1") $(_wt_shquote "$3")"
}
line_check() {
  local plan="${1:-}" row="${2:-}" rec root lk rc name com car out tr
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" || { _wt_refuse "line-unreadable plan=${plan:-<none>}"; return 2; }
  case "$row" in ''|*[!A-Za-z0-9._-]*) _wt_refuse "usage — spawn-worktree.sh check <plan> <row>"; return 2 ;; esac
  bionic_need gate.sh gate_ask && cd "$root" || return 2
  lk="$(_line_check_lock "$rec" "$row")"; _LINE_SELF="${3:-}"
  _LINE_CHECK_PLAN="$plan"; _LINE_CHECK_ROW="$row"; _LINE_CHECK_COM=""; _LINE_CHECK_HELD=""; _LINE_CHECK_WHY=""; _LINE_WATCHED=""
  LINE_PROBE=""
  _LINE_LT=""; _LINE_JT=""; _LINE_LEASED=""; _LINE_CHECKED=""; _LINE_JUDGED=""; _LINE_OVER=""; _LINE_WAITED=""; _LINE_HELD=""
  trap 'set -- "$?"; _line_carry_end; _line_check_drop "rc$1"' EXIT
  trap 'exit 143' TERM
  _line_me
  if _line_resumed; then _LINE_CHECK_HELD="$lk"
  elif _line_take "$lk" check; then _LINE_CHECK_HELD="$lk"
  else return 0
  fi
  IFS=$'\t' read -r _ name com car _ _ _ out _ _ tr _ <<< "$(_line_check_entry "$rec" "$row")"
  if [ -z "$com" ] || [ "$car" != - ] || [ "$out" = stalled ]; then _line_check_drop; return 0; fi
  _LINE_CHECK_COM="$com"; _line_check_state start "" "row=${row}" "commit=${com}"
  _line_code_mark "$plan" "$root"
  LINE_RETURN_LOG="$(_line_check_log "$rec" "$row")"
  printf 'carry %s %s\n' "$row" "$com"
  _line_check_carry "$plan" "$rec" "$root" "$row" "$name" "$tr"; rc=$?
  _line_carry_end
  case $rc in
    0) _LINE_CHECK_WHY=published ;;
    70) _LINE_CHECK_WHY=stalled ;;
    *) _LINE_CHECK_WHY=returned
       [ -z "$(_line_check_entry "$rec" "$row")" ] \
         || line_returned_event "$plan" "row=${row}" why=refused "detail=rc ${rc}, its words in ${LINE_RETURN_LOG}" >/dev/null \
         || { printf 'stopped: %s %s — its return could not be recorded; no check starts for it again at this commit\n' "$row" "$_LINE_CHECK_COM"
              _LINE_CHECK_WHY=unrecorded; rc=2; } ;;
  esac
  printf 'carried %s rc=%s\n' "$row" "$rc"
  return "$rc"
}
_line_check_entry() { _line_fold "$1" | awk -F'\t' -v r="$2" '$1 == r { print; exit }'; }
_line_check_stopped() {
  awk -v r="$2" -v c="$3" '$1 == "carry" { s = 0 } $1 == "stopped:" { s = ($2 == r && $3 == c) } END { exit !s }' "$(_line_check_log "$1" "$2")" 2>/dev/null
}
_line_check_drop() {
  [ -n "${_LINE_CHECK_HELD:-}" ] || return 0
  [ -z "$_LINE_CHECK_COM" ] \
    || _line_check_state stop "${_LINE_CHECK_WHY:-${1:-rc0}}" "row=${_LINE_CHECK_ROW}" "commit=${_LINE_CHECK_COM}"
  _LINE_CHECK_COM=""; _line_lock_drop "$_LINE_CHECK_HELD"; _LINE_CHECK_HELD=""
}
_line_check_state() {
  line_event "$_LINE_CHECK_PLAN" check "state=$1" "${@:3}" ${2:+"why=$2"} >/dev/null 2>&1 || :
}
# A moved head is the publish's to judge.
_line_check_replaced() {
  [ "$(_line_check_entry "$1" "$2" | cut -f3)" != "$3" ]
}
_line_check_carry() {
  local plan="$1" rec="$2" root="$3" row="$4" name="$5" tr="$6" head com car cand cbase out sui br t debt c rc said again onhead="" nb
  again="$(_line_verb ready)"
  _LINE_KEY="$(_line_landing_key "$root" "$plan" "$row")"
  _line_lease_open "$row" || return 2
  while :; do
    _line_one_head || return 2
    head="$(line_head "$plan")"
    _line_count_git "$plan" "$rec" "$root" "$head"
    com=""; IFS=$'\t' read -r _ _ com car cand cbase _ out sui br t _ <<< "$(_line_check_entry "$rec" "$row")"
    if [ -z "$com" ]; then _line_closed "$rec" "$row" "$name" "$plan" "$root" "$tr"; return $?; fi
    [ -z "$t" ] || tr="$t"; _LINE_CHECK_COM="$com"
    IFS=$'\t' read -r _ LINE_SID debt LINE_DEBT_TOKEN <<< "$(_line_entry_facts "$rec" | awk -F'\t' -v r="$row" '$1 == r { print; exit }')"
    [ "$LINE_SID" != - ] || LINE_SID=""
    # A candidate is built for its first, for the writer's new commit, or for the head the publish sent it to, with the
    # cause the publish heard.
    nb=1
    if [ "$cand" = - ]; then _line_cause_put first
    elif [ "$(git -C "$root" rev-parse --verify -q "${cand}^2" 2>/dev/null)" != "$com" ]; then _line_cause_put ready
    elif [ -n "$onhead" ] && [ "$cbase" != "$head" ]; then :
    else nb=""
    fi
    if [ -n "$nb" ]; then
      [ -n "$_LINE_LT" ] || _LINE_LT="$(landing_tree_take "$root")" || { _LINE_LT=""; _wt_refuse "landing-tree-unavailable root=${root}"; return 2; }
      c="$(line_build "$_LINE_LT" "$head" "$com" "$br")"; rc=$?
      case $rc in
        0) line_candidate_event "$plan" "row=${row}" "base=${head}" "commit=${c}" "tree=${_LINE_LT}" "cause=${LINE_CAUSE}" \
             ${LINE_CAUSE_AT:+"$LINE_CAUSE_AT"} >/dev/null || { _line_unwritable "$rec" "$br"; return 2; }
           onhead=""; continue ;;
        1) _line_conflict "$plan" "$row" "$c" "$tr" "$head"; return 1 ;;
        *) _wt_refuse "landing-tree-unpointable tree=${_LINE_LT} base=${head}"; return 2 ;;
      esac
    fi
    case " $_LINE_CHECKED " in *" $cand "*) ;; *)
      _line_checks "$plan" "$root" "$row" "$cbase" "$cand" "cd $(_wt_shquote "$tr") && ${again}"; rc=$?
      case $rc in 0) ;; 1) return 1 ;; *) return 2 ;; esac
      _LINE_CHECKED="$_LINE_CHECKED $cand" ;;
    esac
    [ "${_LINE_JUDGED%:*}" = "$cbase:$cand" ] || _line_judge "$plan" "$rec" "$root" "$row" "$cbase" "$cand" "$tr" "$br" "$(_line_branch "$plan")" 2>&1 || return 2
    _line_prove_all "$plan" "$rec" "$root" "$row" "$cand" "$cbase" "$cbase" "$sui" "$debt" "$tr" "$again"; rc=$?
    case $rc in
      0) ;;
      3) continue ;;
      4) onhead=1; continue ;;
      5) _line_red "$plan" "$row" "$LINE_SUITE" "$LINE_LOG"; return 1 ;;
      *) return "$rc" ;;
    esac
    _line_one_head || return 2
    said="$(line_publish "$plan" "$row" 2>&1)"
    _line_answer $? "$row" "$root" "$head" "$cand" "$said"; rc=$?
    case $rc in
      0) _line_closed "$rec" "$row" "$name" "$plan" "$root" "$tr"; return $? ;;
      3) onhead=1; _line_cause_heard "$row" "$said" ;;
      1|2) return "$rc" ;;
    esac
    sleep "$LINE_POLL"
  done
}

_line_anchors() {  # <root> <commit> -> 0 every anchor holds · 1 one moved or unreadable · 2 no library
  bionic_need anchors.sh anchors_check || { printf 'anchors-library-unloadable path=%s/anchors.sh\n' "$_LINE_LIB_DIR"; return 2; }
  anchors_check "$1" "$2"
}

# THE COMMENT LINT refuses a comment citing the run on a line a candidate adds to shell or python under hooks/,
# payload/, tests/ or agents-src/ (a line the diff removes elsewhere, bar its indent, is moved, not added). A decision
# or bare assumption id refuses only beside another shape.
_LINE_SHAPES_AWK='
function line_shapes(t, intest,   b, e, f, s, n, i, a, u) {
  b = "(^|[^A-Za-z0-9_])"; e = "([^A-Za-z0-9_]|$)"
  f["epic"] = (t ~ (b "epic[- ]?[0-9]"))
  f["wave"] = (t ~ (b "wave-[0-9]+([^|0-9]|$)") || t ~ (b "wave [0-9]"))
  f["writer"] = (t ~ (b "w[0-9]+-[A-Z]+[0-9]"))
  f["wave-code"] = (t ~ (b "E[0-9]+W[0-9]"))
  f["wave-slice"] = (t ~ (b "W[0-9]+ S[0-9]"))
  f["criterion"] = (t ~ (b "AC-?[0-9]+(\\.[0-9]+)?" e))
  f["requirement"] = (t ~ (b "REQ-?[0-9]+" e))
  f["assumption"] = (t ~ (b "A-orch-[0-9]") || t ~ (b "A-T[0-9]+[-.][0-9]"))
  f["delta"] = (t ~ /\316\224[0-9]/)
  f["review"] = (t ~ (b "review( pass| round)? [0-9]"))
  f["finding"] = (t ~ (b "F[0-9]+" e))
  u = t; gsub(/`[^`]*`/, "", u); gsub(/\302\247T[0-9]+/, "", u)
  f["row"] = (!intest && u ~ "(^|[^A-Za-z0-9_/-])T[0-9]+([^A-Za-z0-9_]|$)")
  f["record-path"] = (t ~ /\.bionic\/docs\/(record|adrs|ideas|specs|requirements|plans|incidents|spikes)\/[A-Za-z0-9]/ \
    || t ~ /(^|[^A-Za-z0-9_\/<])record\/(wave|epic|w[0-9])/)
  n = split("epic wave writer wave-code wave-slice criterion requirement assumption delta record-path review finding row", a, " ")
  s = ""
  for (i = 1; i <= n; i++) if (f[a[i]]) s = s "," a[i]
  if (s == "") return ""
  if (!f["assumption"] && t ~ (b "A-[0-9]+" e)) {
    s = ""; f["assumption"] = 1
    for (i = 1; i <= n; i++) if (f[a[i]]) s = s "," a[i]
  }
  if (t ~ (b "D[0-9]+" e)) s = s ",decision"
  return substr(s, 2)
}'
# `<file> TAB <line>` per added, unmoved line of a `git diff -U0` carrying a shape; with -v all=1, every one.
_LINE_ADDS_AWK='
function line_trim(t) { sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t); return t }
/^diff --git / { hdr = 1; f = ""; next }
hdr && /^\+\+\+ / { f = substr($0, 5); if (f == "/dev/null") f = ""; else sub(/^b\//, "", f); next }
hdr && /^--- / { next }
/^@@ / { hdr = 0; split($3, c, ","); ln = substr(c[1], 2) + 0; next }
hdr { next }
/^\+/ { if (f != "") { na++; AF[na] = f; AL[na] = ln; AT[na] = substr($0, 2) } ln++; next }
/^-/ { R[line_trim(substr($0, 2))]++; next }
END {
  for (i = 1; i <= na; i++) {
    t = line_trim(AT[i])
    if (R[t] > 0) { R[t]--; continue }
    if (all || line_shapes(AT[i]) != "") print AF[i] "\t" AL[i]
  }
}'
# THE LEXER: `<line> TAB <comment>` per wanted line of one file (want= the numbers, py=1 for python). A comment is an
# unquoted word-start `#` to the line's end outside quotes and heredocs. Frames: c (top, `$( )`, `$(( ))`), b
# (backquotes), d, s, x (`$'…'`), p (`${ }`); PD counts a `$( )`'s parens. strip=1 prints each shell line stripped: a
# comment goes with the blanks before it, as do a whole `#` line in a single-quoted program and a blank top-level
# line; heredoc and string lines, the shebang, and a line after a backslash continuation stay. keep= an ERE whose
# matching comment stays; num=1 prefixes `<line> TAB <k | -> TAB`. With py=1, strip=1 prints each python line with its
# comment gone and drops a line left blank, unless it began inside a triple-quoted string; the shebang stays.
_LINE_LEX_AWK='
function push(k) { d++; K[d] = k; PD[d] = 0 }
function lex_strip(k0,   t, c, tag, drop, was) {
  t = $0; tag = "-"; drop = 0; was = LCONT
  LCONT = com == "" && (K[d] == "c" || K[d] == "b") && match(t, /\\+$/) && RLENGTH % 2
  if (!was && !(FNR == 1 && t ~ /^#!/)) {
    c = com
    if (c == "" && k0 == "s" && t ~ /^[ \t]*#/ && index(t, "\047") == 0) { c = t; sub(/^[ \t]+/, "", c) }
    if (c != "" && keep != "" && c ~ keep) tag = "k"
    else if (com != "") { t = substr(t, 1, length(t) - length(com)); sub(/[ \t]+$/, "", t) }
    else if (c != "") drop = 1
    if (tag == "-" && (k0 == "c" || k0 == "b") && t ~ /^[ \t]*$/) drop = 1
  }
  if (drop) return
  if (num) printf "%d\t%s\t%s\n", FNR, tag, t; else print t
}
function heredoc(s, i,   j, n, c, w, e, strip) {
  j = i + 2; n = length(s); strip = 0; w = ""
  if (substr(s, j, 1) == "-") { strip = 1; j++ }
  while (substr(s, j, 1) == " " || substr(s, j, 1) == "\t") j++
  for (; j <= n; j++) {
    c = substr(s, j, 1)
    if (c == "\047" || c == "\"") {
      e = index(substr(s, j + 1), c)
      if (e == 0) { w = w substr(s, j + 1); j = n; break }
      w = w substr(s, j + 1, e - 1); j += e; continue
    }
    if (c == "\\") { w = w substr(s, j + 1, 1); j++; continue }
    if (index(" \t;&|()<>", c)) break
    w = w c
  }
  if (w != "") { nh++; HT[nh] = w; HS[nh] = strip }
  return j - 1
}
BEGIN { n = split(want, a, " "); for (i = 1; i <= n; i++) W[a[i]] = 1; d = 1; K[1] = "c"; hq = 1 }
py {
  com = ""; n = length($0); pin = tq != ""
  for (i = 1; i <= n; i++) {
    ch = substr($0, i, 1)
    if (tq != "") { if (substr($0, i, 3) == tq) { tq = ""; i += 2 } else if (ch == "\\") i++; continue }
    if (sq != "") { if (ch == "\\") i++; else if (ch == sq) sq = ""; continue }
    if (ch == "#") { com = substr($0, i); break }
    if (ch == "\047" || ch == "\"") { if (substr($0, i, 3) == ch ch ch) { tq = ch ch ch; i += 2 } else sq = ch }
  }
  sq = ""
  if (com != "" && (FNR in W)) printf "%d\t%s\n", FNR, com
  if (strip) {
    t = $0
    if (com != "" && !(FNR == 1 && t ~ /^#!/)) { t = substr(t, 1, length(t) - length(com)); sub(/[ \t]+$/, "", t) }
    if (pin || t !~ /^[ \t]*$/) { if (num) printf "%d\t-\t%s\n", FNR, t; else print t }
  }
  next
}
inh {
  if (strip) { if (num) printf "%d\t-\t%s\n", FNR, $0; else print }
  t = $0; if (HS[hq]) sub(/^\t+/, "", t)
  if (t == HT[hq]) { hq++; if (hq > nh) { inh = 0; nh = 0; hq = 1 } }
  next
}
{
  com = ""; n = length($0); prev = ""; LK0 = K[d]
  for (i = 1; i <= n; i++) {
    ch = substr($0, i, 1); k = K[d]
    if (k == "s") { if (ch == "\047") d--; prev = ch; continue }
    if (ch == "\\") { i++; prev = "x"; continue }
    if (k == "x") { if (ch == "\047") d--; prev = ch; continue }
    if (ch == "$") {
      c2 = substr($0, i + 1, 1)
      if (c2 == "(") { push("c"); PD[d] = 1; i++; if (substr($0, i + 1, 1) == "(") { PD[d] = 2; i++ } prev = "("; continue }
      if (c2 == "{") { push("p"); i++; prev = "{"; continue }
      if (c2 == "\047" && k != "d") { push("x"); i++; prev = c2; continue }
      prev = ch; continue
    }
    if (ch == "`") { if (k == "b") d--; else push("b"); prev = ch; continue }
    if (k == "d") { if (ch == "\"") d--; prev = ch; continue }
    if (k == "p") {
      if (ch == "}") d--; else if (ch == "\047") push("s"); else if (ch == "\"") push("d")
      prev = ch; continue
    }
    if (ch == "\047") { push("s"); prev = ch; continue }
    if (ch == "\"") { push("d"); prev = ch; continue }
    if (ch == "#" && (prev == "" || index(" \t;&|()<>", prev))) { com = substr($0, i); break }
    if (ch == "(" && d > 1 && k == "c") PD[d]++
    else if (ch == ")" && d > 1 && k == "c") { PD[d]--; if (PD[d] <= 0) d-- }
    else if (ch == "<" && substr($0, i + 1, 1) == "<") {
      if (substr($0, i + 2, 1) == "<") i += 2; else i = heredoc($0, i)
    }
    prev = ch
  }
  if (com != "" && (FNR in W)) printf "%d\t%s\n", FNR, com
  if (strip) lex_strip(LK0)
  if (nh >= hq) inh = 1
}'
_line_comment_lint() {  # <root> <base> <candidate> -> `<file>:<line> <shapes>` per hit; 0 none · 1 hits · 2 unreadable
  local root="$1" base="$2" cand="$3" diff adds f lines py hits="" out
  diff="$(git -C "$root" -c core.quotePath=false diff -U0 --no-color --no-ext-diff --no-textconv --no-renames \
    --src-prefix=a/ --dst-prefix=b/ "$base" "$cand" -- 'hooks/*.sh' 'hooks/*.py' 'payload/*.sh' 'payload/*.py' \
    'tests/*.sh' 'tests/*.py' 'agents-src/*.sh' 'agents-src/*.py' 2>&1)" \
    || { printf 'diff-unreadable base=%s candidate=%s — %s\n' "$base" "$cand" "$(printf '%s\n' "$diff" | head -1)"; return 2; }
  adds="$(printf '%s\n' "$diff" | LC_ALL=C awk "$_LINE_SHAPES_AWK$_LINE_ADDS_AWK")"
  [ -n "$adds" ] || return 0
  for f in $(printf '%s\n' "$adds" | cut -f1 | awk '!seen[$0]++'); do
    lines="$(printf '%s\n' "$adds" | awk -F'\t' -v f="$f" '$1 == f { printf "%s ", $2 }')"
    py=0; case "$f" in *.py) py=1 ;; esac
    out="$(git -C "$root" show "${cand}:${f}" 2>/dev/null | LC_ALL=C awk -v want="$lines" -v py="$py" "$_LINE_LEX_AWK")"
    hits="${hits}$(printf '%s\n' "$out" | LC_ALL=C awk -F'\t' -v f="$f" "$_LINE_SHAPES_AWK"'
      NF { s = line_shapes(substr($0, index($0, "\t") + 1), f ~ /^tests\//); if (s != "") print f ":" $1 " " s }')
"
  done
  hits="$(printf '%s' "$hits" | awk 'NF')"
  [ -n "$hits" ] || return 0
  printf '%s\n' "$hits"
  return 1
}

# Each landed row's change, `<row> TAB <base> TAB <commit>` in landing order: the row's newest published commit and the
# base of the candidate that made it, `-` when no candidate names it (a landing git saw). 2 the log unread.
line_row_landings() {  # <plan>
  local evs
  { bionic_need reader.sh reader_q_log && evs="$(reader_q_log "$1" --ev candidate,published)"; } || return 2
  printf '%s\n' "$evs" | awk -F'|' "$_READER_AWK"'
    ev() == "candidate" { b[line_kv("commit")] = line_kv("base") }
    ev() == "published" && line_kv("row") != "" && line_kv("commit") != "" { c[r = line_kv("row")] = line_kv("commit"); o[r] = NR }
    END { for (r in c) printf "%d\t%s\t%s\t%s\n", o[r], r, (b[c[r]] != "" ? b[c[r]] : "-"), c[r] }' | sort -n | cut -f2-
}

# The comment lint, the cut lint, then the project's static checks: one hit a line; 0 none · 1 hits · 2 unreadable, with why.
_line_lint_all() {  # <root> <tree> <base> <candidate> <run log>
  local a b c ra rb rc
  a="$(_line_comment_lint "$1" "$3" "$4")"; ra=$?
  [ "$ra" -le 1 ] || { printf '%s\n' "$a"; return 2; }
  c="$(_line_cut_lint "$1" "$3" "$4" "$5")"; rc=$?
  [ "$rc" -le 1 ] || { printf '%s\n' "$c"; return 2; }
  b="$(_line_lints "$1" "$2" "$3" "$4")"; rb=$?
  [ "$rb" -le 1 ] || { printf '%s\n' "$b"; return 2; }
  [ "$ra$rc$rb" != 000 ] || return 0
  printf '%s\n' "$a" "$c" "$b" | awk 'NF'
  return 1
}

# Each `section "<title>"` of tests/*.test.sh at <rev>, `<file> TAB <title>`, the title read as the census reads it
# (tests/RUBRIC.md): the text to the line's last quote, a leading `§` dropped. 2 when git cannot read <rev>.
_line_sections() {  # <root> <rev>
  local out rc
  out="$(git -C "$1" grep -I --no-color -e '^[[:space:]]*section[[:space:]][[:space:]]*"' "$2" -- 'tests/*.test.sh' 2>&1)"; rc=$?
  [ "$rc" -le 1 ] || { printf 'sections-unreadable at=%s — %s\n' "$2" "$(printf '%s\n' "$out" | head -1)"; return 2; }
  [ "$rc" -eq 0 ] || return 0
  printf '%s\n' "$out" | LC_ALL=C awk -v n="$((${#2} + 2))" '{ s = substr($0, n); i = index(s, ":"); t = substr(s, i + 1)
    sub(/^[[:space:]]*section[[:space:]]+"/, "", t); sub(/"[^"]*$/, "", t); if (index(t, "§") == 1) t = substr(t, length("§") + 1)
    gsub(/\t/, " ", t); print substr(s, 1, i - 1) "\t" t }'
}
# _line_defines <root> <rev> <path> [<function>] -> 0 when <rev> holds the path, and with a function, a line defining it.
_line_defines() {
  [ -n "${4:-}" ] || { git -C "$1" cat-file -e "$2:$3" 2>/dev/null; return; }
  local b
  b="$(git -C "$1" show "$2:$3" 2>/dev/null)" || return 1
  grep -Eq "^[[:space:]]*(function[[:space:]]+)?$4[[:space:]]*\(\)" <<< "$b"
}

# THE CUT LINT: a section title tests/*.test.sh hold fewer times in a suite at the candidate than at <base>, and fewer
# times in them all, owes a `cut:` line in the cuts record beside the run's log (lib/proof.sh `proof_cuts_lines`). A
# title moved to another suite is no cut; one changed in place is. A cut's caught-by section stands in the candidate and
# its red log fails under it, or its gone-with code stands at <base> and not in the candidate. A rewrite keeps its
# title, so no lint finds it: its line is held by `session-poker.sh record-check`.
_line_cut_lint() {  # <root> <base> <candidate> <run log> -> `CUT <file> § <title> — <why>` per hit; 0 · 1 · 2 unreadable
  local root="$1" base="$2" cand="$3" cuts="${4%/*}/cuts.md" docs ch was now cut lines="" file title row fn p why hits="" cf ct gw red
  ch="$(git -C "$root" diff --name-only --no-renames "$base" "$cand" -- 'tests/*.test.sh' 2>&1)" \
    || { printf 'diff-unreadable base=%s candidate=%s — %s\n' "$base" "$cand" "$(printf '%s\n' "$ch" | head -1)"; return 2; }
  [ -n "$ch" ] || return 0
  was="$(_line_sections "$root" "$base")" || { printf '%s\n' "$was"; return 2; }
  now="$(_line_sections "$root" "$cand")" || { printf '%s\n' "$now"; return 2; }
  cut="$(LINE_NOW="$now" LC_ALL=C awk -F'\t' 'BEGIN { n = split(ENVIRON["LINE_NOW"], L, "\n")
      for (i = 1; i <= n; i++) if (L[i] != "") { split(L[i], x, "\t"); c[L[i]]++; tc[x[2]]++ } }
    NF { b[$0]++; tb[$2]++ } END { for (k in b) { split(k, x, "\t"); if (b[k] > c[k] && tb[x[2]] > tc[x[2]]) print k } }' <<< "$was" | LC_ALL=C sort)"
  [ -n "$cut" ] || return 0
  [ -n "$4" ] || { printf 'run-log-unknown — the cut lint reads the cuts record beside the run log\n'; return 2; }
  bionic_need proof.sh proof_cuts_red && bionic_need roots.sh docs_root \
    || { printf 'library-unloadable — lib/proof.sh or lib/roots.sh under %s\n' "$_LINE_LIB_DIR"; return 2; }
  docs="$(docs_root "$root")"
  [ ! -f "$cuts" ] || lines="$(proof_cuts_lines "$cuts")" || { printf 'cuts-unreadable path=%s\n' "$cuts"; return 2; }
  while IFS=$'\t' read -r file title; do
    [ -n "$file" ] || continue
    row="$(printf '%s\n' "$lines" | LC_ALL=C awk -F'\t' -v f="$file" -v t="$title" '
      function same(a, b) { return index(a, b) == 1 && length(a) == length(b) }
      $2 == "cut" && same($3, f) && same($4, t) { r = $0 } END { if (r != "") print r }')"
    why=""
    if [ -z "$row" ]; then
      why="no cut: line names it in ${cuts#"$docs/"}; write \`cut: ${file} § ${title} · fault: <what was planted> · caught-by: <file> § <title> · red: <log>\` or \`cut: ${file} § ${title} · gone-with: <deleted path>[:<function>]\` there, then land again"
    else
      IFS=$'\t' read -r _ _ _ _ _ cf ct gw red <<< "$row"
      if [ "$gw" != - ]; then
        p="${gw%%:*}"; fn=""; case "$gw" in *:*) fn="${gw#*:}" ;; esac
        case "$fn" in *[!A-Za-z0-9_]*) why="its gone-with code ${gw} is not <path>:<function>" ;; esac
        [ -n "$why" ] || ! _line_defines "$root" "$cand" "$p" "$fn" || why="its gone-with code ${gw} stands in the candidate"
        [ -n "$why" ] || _line_defines "$root" "$base" "$p" "$fn" || why="its gone-with code ${gw} is not in the base, so the change deleted no such code"
      elif ! LC_ALL=C awk -F'\t' -v f="$cf" -v t="$ct" '
          function same(a, b) { return index(a, b) == 1 && length(a) == length(b) } same($1, f) && same($2, t) { h = 1; exit } END { exit !h }' <<< "$now"; then
        why="its caught-by section ${cf} § ${ct} is not in the candidate"
      else
        why="$(proof_cuts_red "$docs" "$red" "$ct")" && why=""
      fi
    fi
    [ -z "$why" ] || hits="${hits}CUT ${file} § ${title} — ${why}"$'\n'
  done <<< "$cut"
  [ -n "$hits" ] || return 0
  printf '%s' "$hits"
  return 1
}

# The candidate's own tests/lib/lint.sh over every file the range changed. A hit is the row's on a line the range
# added or naming no line; one on an older line stands from before.
_line_lints() {  # <root> <tree> <base> <candidate> -> the row's hits; 0 none · 1 hits · 2 unreadable, with the reason
  local root="$1" t="$2" base="$3" cand="$4" paths diff out err rc
  git -C "$root" cat-file -e "${cand}:tests/lib/lint.sh" 2>/dev/null || return 0
  landing_tree_point "$t" "$cand" || { printf 'landing-tree-unpointable tree=%s base=%s\n' "$t" "$cand"; return 2; }
  paths="$(git -C "$root" -c core.quotePath=false diff --name-only --no-renames "$base" "$cand" 2>&1)" \
    || { printf 'diff-unreadable base=%s candidate=%s — %s\n' "$base" "$cand" "$(printf '%s\n' "$paths" | head -1)"; return 2; }
  [ -n "$paths" ] || return 0
  err="$(mktemp "${TMPDIR:-/tmp}/line-lint.XXXXXX")" || { printf 'no temporary file for the lint\n'; return 2; }
  out="$(printf '%s\n' "$paths" | bash "$t/tests/lib/lint.sh" "$t" 2>"$err")"; rc=$?
  case $rc in
    0) rm -f "$err"; return 0 ;;
    1) rm -f "$err" ;;
    *) printf 'tests/lib/lint.sh exited %s — %s\n' "$rc" "$(head -1 "$err")"; rm -f "$err"; return 2 ;;
  esac
  diff="$(git -C "$root" -c core.quotePath=false diff -U0 --no-color --no-ext-diff --no-textconv --no-renames \
    --src-prefix=a/ --dst-prefix=b/ "$base" "$cand" 2>&1)" \
    || { printf 'diff-unreadable base=%s candidate=%s — %s\n' "$base" "$cand" "$(printf '%s\n' "$diff" | head -1)"; return 2; }
  out="$(printf '%s\n' "$diff" | LC_ALL=C awk -v all=1 "$_LINE_SHAPES_AWK$_LINE_ADDS_AWK" \
    | LINE_LINT_HITS="$out" LC_ALL=C awk -F'\t' 'BEGIN { n = split(ENVIRON["LINE_LINT_HITS"], H, "\n") } { A[$1 ":" $2] = 1 }
      END { for (i = 1; i <= n; i++) { split(H[i], w, " "); if (H[i] == "") continue
              if (w[2] !~ /:[0-9]+$/ || (w[2] in A)) print H[i] } }')"
  [ -n "$out" ] || return 0
  printf '%s\n' "$out"
  return 1
}

# WHAT A TEST CITES: a section (`x.test.sh §NAME`) or words in backticks or double quotes (a backtick span naming a
# suite or section is the command). A criterion at its dispatch's sum, not waived, holds the row when the candidate
# deletes the section's line or the words from every tracked file. The awk reads `R` the sums, `X` each waived
# criterion, `C` each criterion now, then `D` and the diff; it prints each cite a removed line touches.
_LINE_CITES_AWK='
  function sect(s, nm,   p, c, L) { L = length("§")
    while ((p = index(s, "§" nm)) > 0) { c = substr(s, p + L + length(nm), 1); if (c !~ /[A-Za-z0-9_-]/) return 1; s = substr(s, p + L) }
    return 0 }
  function cite(t, c, su, w,   k) { k = t SUBSEP c SUBSEP su SUBSEP w; if (k in had) return; had[k] = 1
    nk++; ct[nk] = t; cc[nk] = c; cs[nk] = su; cw[nk] = w }
  function cites(c, e,   n, seg, i, t, j, nt, tok, p, rest, su, w, L) { L = length("§"); su = ""
    n = split(e, seg, "`")
    for (i = 1; i <= n; i++) { t = seg[i]
      if (i % 2 == 0 && t !~ /[.]test[.]sh/ && !index(t, "§")) { w = t; gsub(/^[ ]+|[ ]+$/, "", w); if (w != "") cite("W", c, "", w); continue }
      if (i % 2 == 1) { rest = t; while (match(rest, /"[^"]+"/)) { cite("W", c, "", substr(rest, RSTART + 1, RLENGTH - 2)); rest = substr(rest, RSTART + RLENGTH) } }
      nt = split(t, tok, /[ ]+/)
      for (j = 1; j <= nt; j++) { rest = tok[j]
        if (match(rest, /[A-Za-z0-9_\/.-]*[.]test[.]sh/)) su = substr(rest, RSTART, RLENGTH)
        while ((p = index(rest, "§")) > 0) { rest = substr(rest, p + L); if (su != "" && match(rest, /^[A-Za-z0-9_-]+/)) cite("S", c, su, substr(rest, 1, RLENGTH)) } } } }
  !part && $1 == "R" { n = split($2, a, ","); for (i = 1; i <= n; i++) { p = index(a[i], ":"); was[substr(a[i], 1, p - 1)] = substr(a[i], p + 1) }; next }
  !part && $1 == "X" { off[$2] = 1; next }
  !part && $1 == "C" { if (($2 in was) && was[$2] == $3 && !($2 in off)) cites($2, $4); next }
  !part && $0 == "D" { part = 1; next }
  !part { next }
  /^diff --git / { hdr = 1; f = ""; next }
  hdr && /^--- a\// { f = substr($0, 7); next }
  hdr && /^[+][+][+] b\// { f = substr($0, 7); next }
  /^@@/ { hdr = 0; next }
  hdr || !/^-/ { next }
  { s = substr($0, 2)
    for (k = 1; k <= nk; k++) if (!(k in hit)) {
      if (ct[k] == "S" && (f == cs[k] || f == "tests/" cs[k]) && sect(s, cw[k])) hit[k] = f
      else if (ct[k] == "W" && index(s, cw[k])) hit[k] = "-" } }
  END { for (k = 1; k <= nk; k++) if (k in hit) printf "%s\t%s\t%s\t%s\n", ct[k], cc[k], hit[k], cw[k] }'
_line_stale() {  # <plan> <row> <root> <base> <candidate> -> `<criterion><TAB><what it deletes>` per criterion held; 0 none · 1 held · 2 unreadable
  # Folded from the log as it stands: the landing decides.
  local plan="$1" row="$2" root="$3" base="$4" cand="$5" _PROOF_FRESH=1 rec rc cells crit diff hits out="" k c p w
  bionic_need proof.sh _proof_records || { printf 'proof-unloadable lib=%s\n' "$_LINE_LIB_DIR"; return 2; }
  rec="$(_proof_ask "$plan" reader_q_status "$plan" "$row")"; rc=$?
  case $rc in 0) ;; 1) return 0 ;; *) printf 'log-unreadable plan=%s\n' "$plan"; return 2 ;; esac
  rec="$(printf '%s\n' "$rec" | sed -n 's/^criteria=//p')"
  [ -n "$rec" ] || return 0
  bionic_need plan-read.sh plan_read_criterion_sums || { printf 'plan-read-unloadable lib=%s\n' "$_LINE_LIB_DIR"; return 2; }
  crit="$(plan_read_criterion_sums "$plan" test)"
  case $? in 0) ;; 1) return 0 ;; *) printf 'plan-unreadable plan=%s\n' "$plan"; return 2 ;; esac
  cells="$(_proof_ask "$plan" reader_cells "$plan")" || { printf 'log-unreadable plan=%s\n' "$plan"; return 2; }
  diff="$(git -C "$root" -c core.quotePath=false diff -U0 --no-color --no-ext-diff --no-textconv --no-renames \
    --src-prefix=a/ --dst-prefix=b/ "$base" "$cand" 2>&1)" \
    || { printf 'diff-unreadable base=%s candidate=%s — %s\n' "$base" "$cand" "$(printf '%s\n' "$diff" | head -1)"; return 2; }
  hits="$({ printf 'R\t%s\n' "$rec"; printf '%s\n' "$cells" | awk -F'\037' '$3 == "waiver" { print "X\t" $1 }'
            printf '%s\n' "$crit" | sed 's/^/C	/'; printf 'D\n%s\n' "$diff"; } \
    | LC_ALL=C awk -F'\t' "$_LINE_CITES_AWK")"
  [ -n "$hits" ] || return 0
  while IFS=$'\t' read -r k c p w; do
    if [ "$k" = S ]; then
      ! git -C "$root" cat-file -e "$cand:$p" 2>/dev/null \
        || ! git -C "$root" show "$cand:$p" | LC_ALL=C grep -E "§${w}([^A-Za-z0-9_-]|\$)" >/dev/null || continue
      out="${out}${c}	§${w} of ${p}
"
    else
      git -C "$root" grep -qF -e "$w" "$cand" -- 2>/dev/null
      case $? in 0) continue ;; 1) ;; *) printf 'grep-unreadable candidate=%s\n' "$cand"; return 2 ;; esac
      out="${out}${c}	the words \"${w}\"
"
    fi
  done <<EOF
$hits
EOF
  [ -n "$out" ] || return 0
  printf '%s' "$out" | awk -F'\t' '!($1 in w) { o[++n] = $1 } { w[$1] = ($1 in w) ? w[$1] "; " $2 : $2 } END { for (i = 1; i <= n; i++) print o[i] "\t" w[o[i]] }'
  return 1
}
# The row returned `why=stale`, one STALE line per criterion held, or refused when the check cannot read.
_line_stale_say() {  # <plan> <row> <root> <base> <candidate> -> 0 nothing held · 1 returned · 2 refused
  local out
  out="$(_line_stale "$@")"
  case $? in
    0) return 0 ;;
    1) line_returned_event "$1" "row=$2" why=stale "detail=${out%%$'\n'*}" >/dev/null
       printf '%s\n' "$out" | while IFS=$'\t' read -r c w; do
         printf 'STALE %s %s — the row deletes %s, which the test of %s cites; restate its row in the Test design of the plan, or have it waived, then land again\n' "$2" "$c" "$w" "$c"
       done
       return 1 ;;
    *) _wt_refuse "stale-unreadable row=$2 — ${out:-the check printed nothing}"; return 2 ;;
  esac
}

# The entry left the fold while carried: LANDED when a landing is its last close (a git merge too), else RETURNED, why
# and log.
_line_closed() {  # <rec> <row> <name> <plan> <root> <tree> -> 0 published · 1
  local last s m
  last="$(reader_kinds "$1" ready,returned,published -v r="$2" '
    function d(x) { return x == "" ? "-" : x }
    line_kv("row") != r { next } line_ev() == "ready" { o = 1; next }
    line_ev() == "published" { l = line_kv("commit"); a = line_kv("at"); s = d(line_kv("suites")); m = d(line_kv("command")) }
    o { o = 0; c = line_kv("at"); w = line_ev() == "returned" ? d(line_kv("why")) " " d(line_kv("log")) : "" }
    END { print (l != "" && a >= c ? "published " l " " s " " m : w != "" ? "returned " w : "") }' 2>/dev/null)"
  case "$last" in
    published\ *)
      read -r _ last s m <<< "$last"; [ "$s" != - ] || s=none
      printf 'LANDED %s %s\n' "$2" "$last"; _line_growth "$4"; _line_stops "$4" "$5"; _line_owed "$1" "$5" "$2" "$last" "$3" "$s" "${m:--}" "$6"; return 0 ;;
  esac
  printf 'RETURNED %s%s\n' "$2" "${last#returned}"; return 1
}

# A green proves only when the gate admitted its run (admitted= an epoch), or it is a whole run's (kind=regression) or
# an older line with no admitted=.
_LINE_GREEN_AWK='function line_green(  a) { a = line_kv("admitted"); return line_kv("result") == "green" && (a ~ /^[0-9]+$/ || !index($0, "|admitted=") || line_kv("kind") == "regression") }'
# Proved: the latest green, red or absent verdict at <commit> or its tree=, of any row, is a proving green or absent.
_line_proved() {  # <rec> <suite> <commit> [full] -> that verdict's commit [result log admitted], when proved
  local t
  case "$3" in ''|*[!0-9a-f]*) return 1 ;; esac
  line_held "$1" || return 1
  t="$(git rev-parse -q --verify "$3^{tree}" 2>/dev/null)" || t=""
  reader_kinds "$1" verdict -v s="$2" -v c="$3" -v t="$t" -v f="${4:-}" "$_LINE_GREEN_AWK"'
    (line_kv("commit") == c || (t != "" && line_kv("tree") == t)) && line_kv("suite") == s {
      v = line_kv("result"); if (v == "green" || v == "red" || v == "absent") { ok = (v == "absent" || line_green())
        o = line_kv("commit") (f == "" ? "" : "\t" v "\t" line_kv("log") "\t" line_kv("admitted")) } }
    END { if (!ok) exit 1; print o }' 2>/dev/null
}

# The `none` logs since the entry's last stall or close, not its last `ready`: a bounded ready writes one each call.
_line_none_logs() {  # <rec> <row> <candidate> <suite>
  _line_seen "$@" '{ n = split(line_kv("nones"), l, ","); for (i = 1; i <= n; i++) print l[i] }'
}
_line_red_log() {  # <rec> <row> <candidate> <suite> -> its red verdict's log since the entry opened
  _line_seen "$@" '{ if (line_kv("result") == "red" && line_kv("log") != "") print line_kv("log") }'
}
_line_seen() {  # <rec> <row> <candidate> <suite> <program>
  bionic_need reader.sh reader_filter || return 2
  reader_filter "$1" "$LINE_ENTRY_EVENTS" state -v r="$2" -v c="$3" -v s="$4" '$1 == "seen" && line_kv("row") == r && line_kv("commit") == c && line_kv("suite") == s '"$5" 2>/dev/null
}

# Sets LINE_RED: declared (the row's debt suite), standing (`_line_same_red`), row, or replaced | gate. The head runs once per head and suite, a `verdict` at `commit=<head>`; a standing red is written
# once per head, suite and cause; an environment one prints `STANDING <row> <suite> cause=environment against=<run> log=<log>`.
_line_red_owner() {  # <plan> <rec> <row> <cbase> <suite> <candidate's log> <debt> <candidate>
  local plan="$1" rec="$2" row="$3" s="$5" head hr="" hl="" cause against
  if [ "${s##*/}" = "$7" ]; then LINE_RED=declared; return 0; fi
  LINE_RED=row
  head="$(line_head "$plan")" || return 0
  IFS=$'\t' read -r hr hl <<EOT
$(_line_head_verdict "$rec" "$head" "$s")
EOT
  if [ -z "$hr" ]; then
    _line_once "$plan" "$rec" "$row" "$head" "$4" "$s" "${8:-}"
    case "$LINE_RESULT" in
      green|red|none) hr="$LINE_RESULT"; hl="$LINE_LOG" ;;
      discarded) LINE_RED=replaced; return 0 ;;
      *) LINE_RED="$LINE_RESULT"; return 0 ;;
    esac
  fi
  [ "$hr" = red ] || return 0
  if _line_same_red "$6" "$hl"; then
    LINE_RED=standing
    cause="$(_line_cause "$plan" "$rec" "$head" "${8:-}" "$s")"; against="${cause#* }"; cause="${cause%% *}"
    [ -n "$(reader_kinds "$rec" standing -v h="$head" -v s="$s" -v c="$cause" '
      line_kv("head") == h && line_kv("suite") == s && line_kv("cause") == c { print; exit }' 2>/dev/null)" ] \
      || line_event "$plan" standing "head=${head}" "suite=${s}" "lines=$(_line_fails "$hl" | awk 'END { print NR }')" "log=${hl}" \
           "cause=${cause}" "against=${against}" >/dev/null
    [ "$cause" != environment ] || printf 'STANDING %s %s cause=environment against=%s log=%s\n' "$row" "$s" "$against" "$hl"
  fi
}
# One run alone through the gate, its verdict written: in the judge's tree, else the candidate's once siblings end.
_line_once() {  # <plan> <rec> <row> <commit> <cbase> <suite> <candidate>
  local jt
  [ -n "$_LINE_JT" ] || _LINE_JT="$(landing_tree_take "$(_line_root "$1")")" || _LINE_JT=""
  jt="$_LINE_JT"
  if [ -z "$jt" ]; then
    _line_drain_stop await "$1" "$2" "$3" "$7" "$5"
    jt="$_LINE_LT"; _LINE_REPASS=1
  fi
  landing_tree_point "$jt" "$4" || { LINE_RESULT=gate; LINE_LOG="landing-tree-unpointable tree=${jt} base=${4}"; return 0; }
  _LINE_FIRST=""; _LINE_WHY=-
  _line_room_one "$1" "$2" "$3" "$5" || return 0
  LINE_ASKED="$_LINE_FIRST"; LINE_BEHIND="$_LINE_WHY"; _LINE_FIRST=""; _LINE_WHY=-
  _line_watch "$7" "$5" || return 0
  _line_prove "$1" "$2" "$3" "$4" "$5" "$jt" "$6"
  _LINE_GRANT=0; _LINE_ASK=1   # the pass asks again
  case "$LINE_RESULT" in
    green|red|none|discarded) _line_verdict_put "$1" "$3" "$4" "$6" "$LINE_RESULT" "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null ;;
  esac
}
# THE RED'S ROW: <suite> is run over the landings' prefixes, halving to the first that adds a failing line over the
# head; that row's commit runs once more and is LINE_CULPRIT (LINE_LOG) only when red again. rc 1, nobody named:
# the second run was not red or the base moved; rc 2 refused.
_line_bisect() {  # <plan> <rec> <head> <suite> <rows, comma-joined> <their candidates> <the first row's base>
  local lo=0 hi l R C
  IFS=, read -r -a R <<< "-,$5"; IFS=, read -r -a C <<< "$7,$6"
  hi=$((${#R[@]} - 1))
  while [ $((hi - lo)) -gt 1 ]; do
    l=$(((lo + hi) / 2))
    [ -n "$(_line_head_verdict "$2" "${C[l]}" "$4")" ] || _line_probe "$1" "$2" "${R[l]}" "${C[l]}" "$4" "${C[l-1]}" || return
    if _line_new_red "$2" "${C[l]}" "$4" "$3"; then hi=$l; else lo=$l; fi
  done
  l="$(_line_head_verdict "$2" "${C[hi]}" "$4")"
  _line_probe "$1" "$2" "${R[hi]}" "${C[hi]}" "$4" "${C[hi-1]}" || return
  _line_new_red "$2" "${C[hi]}" "$4" "$3" || return 1
  LINE_CULPRIT="${R[hi]}"; LINE_CC="${C[hi]}"; LINE_LOG="${l#*$'\t'}"
}
# A WHOLE RUN'S RED: <suite>, red at <head>, is bisected over the landings since F, the newest whole run it was green
# in; prints and records the landing (a verdict, whole=<head>) or `standing <suite>`. rc 1 none named, 2 refused.
line_whole_red() {  # <plan> <suite> <head>
  local rec root f rows="" cands="" all=" " c r rc
  rec="$(line_log "$1")" && root="$(_line_root "$1")" || return 2
  _line_past_open "$1" "$root" "$2" "$3" || return
  f="$LINE_FLOOR"; rc=1
  while read -r c r _; do rows="$rows,${r%%,*}"; cands="$cands,$c"; all="$all$c=$r "; done <<< "$LINE_PAST"
  _line_probe "$1" "$rec" - "$f" "$2" "$f" || rc=2
  case "$rc$LINE_RESULT" in
    1red) line_event "$1" standing "head=$3" "suite=$2" "log=$LINE_LOG" cause=code against=- >/dev/null && echo "standing $2" && rc=0 ;;
    1green) _line_bisect "$1" "$rec" "$f" "$2" "${rows#,}" "${cands#,}" "$f"; rc=$?
      [ "$rc" != 0 ] || { line_verdict_event "$1" "row=$LINE_CULPRIT" "commit=$LINE_CC" "suite=$2" result=red "log=$LINE_LOG" \
        "whole=$3" >/dev/null && r="${all#* $LINE_CC=}" && echo "$2 red at ${r%% *} ${LINE_CC:0:12}, green at the whole run at ${f:0:12}"; } ;;
  esac
  _line_past_close
  return "$rc"
}
# A SEARCH'S GROUND: LINE_FLOOR the newest whole run below <head> green in <suite>; LINE_PAST `<commit> <rows> <kind>`
# per first-parent commit past it, oldest first; a landing tree held. rc 1 no such run (said) or no commit; 2 refused.
_line_past_open() {  # <plan> <root> <suite> <head>
  local rc
  bionic_need proof.sh proof_green_floor || return 2
  LINE_FLOOR="$(proof_green_floor "$1" "$2" "$3" "$4")"; rc=$?
  [ "$rc" != 1 ] || { echo "$3 red with no earlier whole run it was green in; no landing can be named"; return 1; }
  [ "$rc" = 0 ] || return 2
  LINE_PAST="$(_proof_past_f "$1" "$2" "$LINE_FLOOR" "$4" "" list | awk '$1 == "landing" { sub(/^row=/, "", $3); print $2, $3, $5 }')"
  [ -n "$LINE_PAST" ] && _LINE_LT="$(landing_tree_take "$2")" || return 1
  _LINE_WHOLE=1; _LINE_KEY="$(_line_landing_key "$2" "$1" whole)"; _line_me; _line_drain_init
}
_line_past_close() { landing_tree_free "$_LINE_LT"; _LINE_LT=""; _LINE_WHOLE=""; }
# A BREAK: <suite>, red in the follower's run at <head>, is run at the floor, then at each commit past it, oldest first;
# the first red is the break. A recorded verdict is read, not run; <head> is never run again, so red nowhere before it
# is its own commit's. Prints `break <commit> <rows> <log>`, or `fault <floor> <log>`, red at the floor too: the test's
# own fault. rc 1 none named (said), 2 refused.
line_break_find() {  # <plan> <suite> <head> <log>
  local rec root c r k v rc=1
  rec="$(line_log "$1")" && root="$(_line_root "$1")" || return 2
  _line_past_open "$1" "$root" "$2" "$3" || return
  if ! _line_probe "$1" "$rec" - "$LINE_FLOOR" "$2" "$LINE_FLOOR"; then rc=2
  elif [ "$LINE_RESULT" = red ]; then echo "fault $LINE_FLOOR $LINE_LOG"; rc=0
  elif [ "$LINE_RESULT" = green ]; then
    while read -r c r k; do
      [ "$k" != prose ] || continue
      if [ "$c" = "$3" ]; then echo "break $c $r $4"; rc=0; break; fi
      v="$(_line_head_verdict "$rec" "$c" "$2")"
      if [ -z "$v" ]; then _line_probe "$1" "$rec" "${r%%,*}" "$c" "$2" "$c" || { rc=2; break; }; v="$LINE_RESULT"$'\t'"$LINE_LOG"; fi
      [ "${v%%$'\t'*}" != red ] || { echo "break $c $r ${v#*$'\t'}"; rc=0; break; }
    done <<< "$LINE_PAST"
  else rc=2
  fi
  _line_past_close
  return "$rc"
}
# A BREAK TAKEN OUT, under the publish lock: <merge> reverted (`-m 1` for a merge) as one commit on the head in a
# landing tree, the branch moved to it as a publish moves it; `break revert=<commit>` and `returned why=break` per row,
# which the tick's RETURNED tells. Else nothing is moved, the revert aborted: `revert=none why=conflict`, `held` (a
# live run in the branch's checkout) or `unmoved`.
line_break_out() {  # <plan> <merge> <rows> <tests> <log> <red head> -> 0 taken out · 1 not · 2 refused
  local plan="$1" m="$2" rec root br lk co head lt rv="" why="" r mf=()
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" && br="$(_line_branch "$plan")" || return 2
  lk="$(_line_lock_dir "$rec")"; _line_lock_take "$lk" break >/dev/null || return 2
  co="$(worktree_checkout_of "$root" "$br")" || co=""
  head="$(line_head "$plan")"
  if [ -n "$co" ] && _line_live_run "$root" "$co" >/dev/null; then why=held
  elif lt="$(landing_tree_take "$root")"; then
    [ "$(git -C "$root" rev-list --parents -n 1 "$m" 2>/dev/null | wc -w)" -lt 3 ] || mf=(-m 1)
    if landing_tree_point "$lt" "$head" && git -C "$lt" revert --no-edit ${mf[@]+"${mf[@]}"} "$m" >/dev/null 2>&1; then
      rv="$(git -C "$lt" rev-parse -q --verify HEAD)"
    else why=conflict; git -C "$lt" revert --abort >/dev/null 2>&1
    fi
    landing_tree_free "$lt"
  fi
  if [ -n "$rv" ]; then
    if [ -n "$co" ]; then GIT_REFLOG_ACTION="line: publish break" git -C "$co" merge --ff-only -q "$rv"
    else git -C "$root" update-ref -m "line: publish break" "refs/heads/$br" "$rv" "$head"; fi >/dev/null 2>&1 || rv=""
  fi
  [ -n "$rv$why" ] || why=unmoved
  line_break_event "$plan" "merge=$m" "rows=$3" "test=$4" "revert=${rv:-none}" ${why:+"why=$why"} "head=$6" "log=$5" >/dev/null
  for r in ${rv:+${3//,/ }}; do
    line_returned_event "$plan" "row=$r" why=break "detail=$4 red since its merge ${m:0:12}, taken out by ${rv:0:12}" "log=$5" "revert=$rv" >/dev/null
  done
  _line_lock_drop "$lk"
  [ -n "$rv" ]
}
# The words of a break left in, and the act it owes.
line_break_said() {  # <break event>
  local t w f
  t="$(line_field "$1" test)"; w="$(line_field "$1" why)"
  case "$w" in
    fault) printf '%s red at the proven version %.12s too: the test'"'"'s own fault, nothing taken out; open a fix task for the test\n' "$t" "$(line_field "$1" floor)"; return 0 ;;
    none) printf '%s red at %.12s with no proven version under it: no merge can be named; open a fix task for the test\n' "$t" "$(line_field "$1" head)"; return 0 ;;
    conflict) f="does not apply on the head" ;;
    held) f="waits on a live run in the branch's checkout" ;;
    *) f="could not be made" ;;
  esac
  printf '%s red since %s %.12s, whose revert %s: nothing taken out; open a fix task for its change\n' "$t" "$(line_field "$1" rows)" "$(line_field "$1" merge)" "$f"
}
# One run of <suite> at <row>'s candidate in the landing tree, its verdict written for <row>. rc 0 written; 1 the base
# moved; 2 refused.
_line_probe() {  # <plan> <rec> <row> <commit> <suite> <the row's base>
  landing_tree_point "$_LINE_LT" "$4" || return 2
  _line_room_one "$1" "$2" "$3" "$6" || { [ "$LINE_RESULT" = replaced ] && return 1; return 2; }
  _line_prove "$1" "$2" "$3" "$4" "$6" "$_LINE_LT" "$5"; _LINE_GRANT=0; _LINE_ASK=1
  case "$LINE_RESULT" in green|red|none|discarded) ;; replaced) return 1 ;; *) return 2 ;; esac
  LINE_PROBE="$5" _line_verdict_put "$1" "$3" "$4" "$5" "$LINE_RESULT" "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null
  [ "$LINE_RESULT" != discarded ]
}
_line_new_red() {  # <rec> <commit> <suite> <head> -> 0 when red and not the same red as the head's run
  local r l hr hl
  IFS=$'\t' read -r r l <<< "$(_line_head_verdict "$1" "$2" "$3")"
  [ "$r" = red ] || return 1
  IFS=$'\t' read -r hr hl <<< "$(_line_head_verdict "$1" "$4" "$3")"
  [ "$hr" = red ] || return 0
  ! _line_same_red "$l" "$hl"
}
# A standing red's cause: `environment <stamp|verdict>:<commit>@<at>`, the newest green of <suite> or whole run at a
# commit with the head's or the candidate's tree; else `code -`.
_line_cause() {  # <plan> <rec> <head> <candidate | empty> <suite>
  local root th tc recs trees run=""
  root="$(_line_root "$1")" && bionic_need proof.sh _proof_records || { echo "code -"; return 0; }
  th="$(git -C "$root" rev-parse -q --verify "${3}^{tree}" 2>/dev/null)"
  tc=""; [ -z "$4" ] || tc="$(git -C "$root" rev-parse -q --verify "${4}^{tree}" 2>/dev/null)"
  recs="$(_proof_records "$root" "$2" | awk -F'\t' -v s="${5##*/}" '$1 == "R" && $5 == "green" && ($4 == s || $4 == "*") { print $3 "\t" $2 "\t" $6 }')"
  if [ -n "$recs" ]; then
    trees="$(printf '%s\n' "$recs" | cut -f1 | sed 's/$/^{tree}/' | git -C "$root" cat-file --batch-check='%(objectname)' 2>/dev/null)"
    run="$( { printf '%s\n' "$trees"; printf -- '--\n'; printf '%s\n' "$recs"; } | awk -F'\t' -v a="$th" -v b="$tc" '
      $0 == "--" && !s { s = 1; next }
      !s { t[++k] = $1; next }
      { i++; x = t[i]; if (x ~ /^[0-9a-f]+$/ && (x == a || x == b) && $2 >= best) { best = $2; r = $3 ":" $1 "@" $2 } }
      END { if (r != "") print r }')"
  fi
  if [ -n "$run" ]; then printf 'environment %s\n' "$run"; else echo "code -"; fi
}
# hooks/poker/line.sh asks for lib/proof.sh by this name.
_line_load_proof() { bionic_need proof.sh _proof_records; }
_line_head_verdict() {  # <rec> <head> <suite> -> `<green|red><TAB><log>` of its latest such verdict
  reader_kinds "$1" verdict -v c="$2" -v s="$3" '
    line_kv("commit") == c && line_kv("suite") == s && (r = line_kv("result")) ~ /^(green|red)$/ { v = r "\t" line_kv("log") }
    END { if (v != "") print v }' 2>/dev/null
}
_line_fails() {  # <log> -> its `FAIL: <label>` lines, indent, carriage return and trailing blanks dropped
  awk '{ sub(/\r$/, ""); sub(/^[ \t]+/, ""); if (index($0, "FAIL: ") != 1) next; sub(/[ \t]+$/, ""); print }' "$1" 2>/dev/null
}
# A run that failed no line is no evidence its red is the head's.
_line_same_red() {  # <candidate's log> <head's log> -> 0 when every failing line, one for one, fails at the head
  { _line_fails "$2" | sed 's/^/h /'; _line_fails "$1" | sed 's/^/c /'; } \
    | awk '{ k = substr($0, 3) } /^h / { h[k]++; next } { n++; if (++c[k] > h[k]) x++ } END { exit !(n > 0 && x == 0) }'
}

# The `debt=` of the entry's latest `ready`, a suite's file name, when its verdict on <candidate> is red.
_line_declared() {  # <rec> <row> <candidate> -> the suite; 1 when nothing is owed
  reader_kinds "$1" ready,returned,published,verdict -v r="$2" -v c="$3" '
    line_kv("row") != r { next } line_ev() == "ready" { d = line_kv("debt"); next } line_ev() != "verdict" { d = ""; next }
    line_kv("commit") == c && (s = line_kv("suite")) != "" { v[s] = line_kv("result") }
    END { if (d != "" && d != "-") for (s in v) { b = s; sub(/.*\//, "", b); if (b == d && v[s] == "red") { print d; exit 0 } }
          exit 1 }' 2>/dev/null
}
# One `debt:` line: row, branch, head, suite, LINE_DEBT_TOKEN, instant. Sets LINE_DEBT_ID and LINE_DEBT_SUITE (empty
# when nothing is owed); rc 1, refused, when it cannot be written.
_line_debt_write() {  # <rec> <row> <row commit> <candidate> <row branch> <at>
  local d
  LINE_DEBT_ID=""; LINE_DEBT_SUITE=""
  d="$(_line_declared "$1" "$2" "$4")" || return 0
  LINE_DEBT_SUITE="$d"
  # The id carries this process's own pid, so two landings in sibling subshells owe two debts.
  if bionic_need root.sh bionic_id && bionic_id; then
    LINE_DEBT_ID="$BIONIC_ID"
    _wt_debt_write "$1" "$LINE_DEBT_ID" "$2" "$5" "$3" "$d" "${LINE_DEBT_TOKEN:--}" && return 0
  fi
  _wt_refuse "debt-unwritten why=proofs-unwritable suite=${d} path=${1} row=${2} — $(bionic_unwritten "the declared red's debt, in the landing record,") (${_WT_PROOFS_SAW:-the append failed}), so nothing is published; make it writable, say ready again"
  LINE_DEBT_ID=""; return 1
}

_line_suite_log() {  # <rec> <row> <suite> <candidate> -> a new `line/<row>-<suite>-<12 hex>[-<n>].log` beside the record
  local d="${1%/*}/line" b p n=1
  mkdir -p "$d" 2>/dev/null
  b="${3##*/}"
  b="${d}/${2//\//-}-${b%.test.sh}-$(printf '%.12s' "$4")"
  p="${b}.log"
  while [ -e "$p" ]; do n=$((n + 1)); p="${b}-${n}.log"; done
  printf '%s' "$p"
}

_line_verdict() {  # <rc> <log> <suite file name>
  case "${1:-}" in ''|*[!0-9]*) echo none; return 0 ;; esac
  if [ "$1" -ge 126 ] || ! _line_ended "$2" "${3:-}" || { [ "$1" != 0 ] && bionic_fork_refused "$2"; }; then echo none
  elif [ "$1" = 0 ]; then echo green; else echo red; fi
}
# Only the suite's own end ends it: its assert.sh tally, or tests/run.sh's row for it, then `Gating:`.
_line_ended() {  # <log> <suite file name> -> 0 when the log holds that suite's end
  [ -n "$2" ] || return 1
  awk -v s="$2" '
    index($0, s ": ") == 1 && substr($0, length(s) + 3) ~ /^[0-9]+\/[0-9]+ passed, [0-9]+ failed( |$)/ { e = 1; exit }
    index($0, "  " s " ") == 1 { t = substr($0, length(s) + 3); sub(/^ +/, "", t); if (index(t, "✓ PASS") == 1 || index(t, "✗ FAIL") == 1) d = 1; next }
    d && /^Gating: [0-9]+ passed, [0-9]+ failed$/ { e = 1; exit }
    END { exit !e }' "$1" 2>/dev/null
}

_line_replaced() {  # <rec> <plan> <row> <cbase> -> 0 when the check's entry closed or its commit changed
  [ -z "${_LINE_WHOLE:-}" ] || return 1   # a whole run's bisect runs over landed rows, which have no entry
  _line_check_replaced "$1" "$3" "${_LINE_CHECK_COM:-}"
}
# Before a run starts, a moved head that conflicts or shares a path stops the pass; the publish carries others.
# Each result sets LINE_LOG with LINE_RESULT, its readers run under `set -u`: a conflict's files, a restart's head.
_line_watch() {  # <candidate> <cbase> -> 1 LINE_RESULT conflict|restart
  local head root out rc
  [ -n "${_LINE_CHECK_ROW:-}" ] && [ -z "${_LINE_WHOLE:-}" ] && [ -n "$1" ] || return 0
  head="$(line_head "$_LINE_CHECK_PLAN")" || return 0
  [ "$head" != "$2" ] && [ "${_LINE_WATCHED:-}" != "$1 $head" ] || return 0
  root="$(_line_root "$_LINE_CHECK_PLAN")" || return 0
  out="$(_line_merge_try "$root" "$head" "$_LINE_CHECK_COM")"; rc=$?
  case $rc in
    1) LINE_RESULT=conflict; LINE_LOG="$out"; _LINE_WATCH_HEAD="$head"; return 1 ;;
    2) return 0 ;;
  esac
  if _line_stands "$root" "$2" "$head" "$1"; then _LINE_WATCHED="$1 $head"; return 0; fi
  LINE_RESULT=restart; LINE_LOG="$head"
  if [ -n "$LINE_SHARED" ]; then _line_cause_put shared "paths=${LINE_SHARED}"; else _line_cause_put base; fi
  return 1
}
_line_watched() {  # <plan> <row> <tree> <what> <files> -> 1 · 4 restart
  [ "$4" = conflict ] || return 4
  _line_conflict "$1" "$2" "$5" "$3" "$_LINE_WATCH_HEAD"; return 1
}

_line_kill_tree() {  # <pid> -> TERM it and every descendant in one `ps` snapshot
  local table frontier next victims="$1" g=0 v
  table="$(ps -Ao pid=,ppid= 2>/dev/null)"; frontier=" $1 "
  while [ "$g" -lt 16 ]; do
    next="$(printf '%s\n' "$table" | awk -v p="$frontier" 'index(p, " " $2 " ") { printf " %s", $1 }')"
    [ -n "$next" ] || break
    victims="${victims}${next}"; frontier="${next} "; g=$((g + 1))
  done
  for v in $victims; do kill -TERM "$v" 2>/dev/null; done
}

# One suite, its runner a process of its own holding the gate's request, so a stopped run's request is counted killed
# and teaches no cost. Sets LINE_RESULT (green | red | none | discarded | replaced | gate) and LINE_LOG.
_line_prove() {  # <plan> <rec> <row> <candidate> <cbase> <landing tree> <suite>
  local rp res
  _line_prove_start "$2" "$3" "$4" "$6" "$7"
  rp="$LINE_RP"; res="$LINE_RES"
  while kill -0 "$rp" 2>/dev/null; do
    if _line_replaced "$2" "$1" "$3" "$5"; then
      _line_prove_kill "$rp" "$res"; return 0
    fi
    sleep "$LINE_POLL"
  done
  wait "$rp" 2>/dev/null
  _line_prove_end "$res" "${7##*/}"
}
_line_prove_start() {  # <rec> <row> <candidate> <tree> <suite> -> LINE_LOG, LINE_RES (result file), LINE_RP (pid)
  LINE_RESULT=""; LINE_RP=""; LINE_RES=""; LINE_AT=-; LINE_PROMISED=-; LINE_ACTUAL=-; LINE_STARTS=""
  LINE_LOG="$(_line_suite_log "$1" "$2" "$5" "$3")"
  # Claimed first, so a sibling started next gets the next free path.
  : > "$LINE_LOG"; LINE_RES="${LINE_LOG%.log}.run"; : > "$LINE_RES"
  # A plain `&` would start the suite with INT and QUIT ignored.
  bionic_job bash -c '. "$1/line.sh" && bionic_need gate.sh gate_ask && shift && _line_runner "$@"' _ \
    "$_LINE_LIB_DIR" "$5" "$4" "$LINE_LOG" "$LINE_RES" "${LINE_ME%%:*}" "${_LINE_KEY:-}" "$1"
  LINE_RP="$BIONIC_JOB_PID"
}
# An ended runner: LINE_RESULT green | red | none, or gate when not admitted (LINE_LOG says why); LINE_AT its
# admission's epoch or `-`. Its result file is removed.
_line_prove_end() {  # <result file> <suite file name>
  local r
  LINE_AT="$(_line_run_at "$1")"
  LINE_PROMISED="$(_line_run_at "$1" promised)"; LINE_ACTUAL="$(_line_run_at "$1" actual)"
  LINE_STARTS="$(sed -n 's/^starts=//p' "$1" 2>/dev/null | head -1)"
  r="$(sed -n 's/^gate=//p' "$1" 2>/dev/null)"
  if [ -n "$r" ]; then
    LINE_RESULT=gate; LINE_LOG="gate_ask rc ${r}"
  elif grep -q '^unstarted=' "$1" 2>/dev/null; then
    LINE_RESULT=none   # nothing started: a command's rc 1 there is no exit code of its own
  else
    LINE_RESULT="$(_line_verdict "$(sed -n 's/^rc=//p' "$1" 2>/dev/null)" "$LINE_LOG" "${2:-}")"
  fi
  rm -f "$1"
}
_line_run_at() {  # <result file> [<field>] -> its `at=` (or <field>) value, `-` when none
  local t
  t="$(sed -n "s/^${2:-at}=//p" "$1" 2>/dev/null | head -1)"
  printf '%s\n' "${t:--}"
}
_line_req_seconds() {  # <request id> promised|actual -> its promise= seconds, or ended less admitted; `-` unsaid
  local d t=""
  d="$(gate_dir 2>/dev/null)" && _gate_read "$d/requests/$1" 2>/dev/null || { echo -; return 0; }
  case "$2" in
    promised) t="${_R_promise##*:}"; [ -n "$_R_promise" ] || t="" ;;
    actual) case "$_R_admitted$_R_ended" in ''|*[!0-9]*) t="" ;; *) [ -n "$_R_admitted" ] && [ -n "$_R_ended" ] && t=$((_R_ended - _R_admitted)) ;; esac ;;
  esac
  case "$t" in ''|*[!0-9]*) t=- ;; esac
  printf '%s\n' "$t"
}
_line_admitted_at() {  # <request id> -> its admitted= epoch, else the clock's
  local d t=""
  d="$(gate_dir 2>/dev/null)" && _gate_read "$d/requests/$1" 2>/dev/null && t="$_R_admitted"
  case "$t" in ''|*[!0-9]*) t="$(_res_now)" ;; esac
  printf '%s\n' "$t"
}
# A runner stopped: LINE_RESULT discarded when the gate had admitted it, else replaced. Its result file is removed.
_line_prove_kill() {  # <pid> <result file>
  _line_kill_tree "$1"; wait "$1" 2>/dev/null
  LINE_AT="$(_line_run_at "$2")"
  LINE_PROMISED="$(_line_run_at "$2" promised)"; LINE_ACTUAL=-   # a run stopped is no measure of the suite
  if grep -q '^admitted=' "$2" 2>/dev/null; then LINE_RESULT=discarded; else LINE_RESULT=replaced; fi
  rm -f "$2"
}

# --- the runs
_line_landing_key() {  # <root> <plan> <row> -> `<project>:<plan slug>:<row>` as a landing key
  local p w
  bionic_need gate.sh gate_ask && bionic_need proof.sh _proof_records || return 0
  p="$(_gate_project "$1")"; w="$(proof_plan_slug "$2")"
  landing_key "$p:$w:$3"
}
# THE LANDING KEY: A-Z a-z 0-9 . _ : / + -, at most 128, byte-wise under every locale: a byte outside is `_` (é is `__`).
# Spelled letter by letter, so no collation widens it; pure bash, so it forks nothing.
LANDING_KEY_ALPHABET='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._:/+-'
landing_key() {  # <text> [<var>] -> the text as a landing key; into <var> when named, else printed
  local LC_ALL=C _lk_s="${1:-}"
  _lk_s="${_lk_s//[!$LANDING_KEY_ALPHABET]/_}"
  _lk_s="${_lk_s:0:128}"
  if [ -n "${2:-}" ]; then printf -v "$2" '%s' "$_lk_s"; else printf '%s\n' "$_lk_s"; fi
}
landing_key_ok() {  # <key> -> 0 when it is not empty and landing_key leaves it as it is
  local _lk_k
  [ -n "${1:-}" ] || return 1
  landing_key "$1" _lk_k
  [ "$_lk_k" = "$1" ]
}
# How many more runners this landing may start, and what a 0 is for. rc 1 not answered now; rc 2 cannot answer.
_line_width_ask() {  # <landing key> -> `<a whole number> <older landing|whole|load> <held> <landings waiting>`
  local n rc w
  bionic_need gate.sh gate_ask && _gate_landing_ok "${1:-}" || return 2
  n="$(_gate_width "$1" 2>/dev/null && printf ' %s %s' "$_G_WHOLE" "$_G_LWAIT")"; rc=$?
  [ "$rc" -eq 0 ] || { [ "$rc" -eq 1 ] && return 1; return 2; }
  set -- $n
  case "${1:-}" in ''|*[!0-9]*) return 2 ;; esac
  w="${2:--}"; [ "$w" != - ] || { w=load; [ "${4:-0}" = 0 ] || w=whole; }
  printf '%s %s %s %s\n' "$1" "$w" "${3:-0}" "${5:-0}"
}
# THE ASK, once every runner of the pass is admitted or ended, so the gate's store holds each: sets _LINE_GRANT and
# LINE_WIDTH (the gate's held count plus it), _LINE_FIRST when the next run was first asked for, _LINE_WHY what the last 0 since
# was for. rc 1 not asked now; rc 2 the gate cannot answer.
_line_ask() {
  local n rc live g w h q
  _line_drain_asking && return 1
  if _line_yields; then _LINE_GRANT=0; _line_waiting "$_LINE_CHECK_ROW" first; return 1; fi
  [ -n "${_LINE_FIRST:-}" ] || _LINE_FIRST="$(_res_now)"
  n="$(_line_width_ask "${_LINE_KEY:-}")"; rc=$?
  [ "$rc" -eq 0 ] || return "$rc"
  live="$(_line_drain_live)"
  read -r g w h q <<< "$n"
  _LINE_GRANT="$g"; _LINE_LIVE="$live"; LINE_WIDTH=$((h + g)); _LINE_LWAIT="${q:-0}"
  [ "$g" -gt 0 ] || _LINE_WHY="$w"
}
_line_waiting() {  # <row> <whole|held|first> [<publish's words>] -> `check state=waiting`, once a row, reason and request
  local req=-
  if [ "$2" = whole ]; then
    req="$(gate_list 2>/dev/null | awk '$2 == "admitted" && $3 == "kind=whole" { print $1; exit }')"
  else
    case "${3:-}" in *"request "*) req="${3#*request }"; req="${req%% *}" ;; esac
  fi
  [ "${_LINE_WAITED:-}" != "$1 $2 ${req:=-}" ] || return 0
  _LINE_WAITED="$1 $2 $req"
  _line_check_state waiting "" "row=$1" "on=$2" "req=$req"
}
# With no place free one run waits in the gate's queue, where a landing goes first; not while a landing waits or a whole runs.
_line_queue_one() {
  [ "${_LINE_LWAIT:-0}" = 0 ] && [ "$_LINE_WHY" != whole ]
}
# Asks until the gate grants at least 1 or the run may queue; else rc 1, LINE_RESULT replaced (the base moved) or gate.
_line_room_one() {  # <plan> <rec> <row> <cbase>
  local rc
  while :; do
    _line_ask; rc=$?
    if [ "$rc" -eq 0 ] && { [ "$_LINE_GRANT" -ge 1 ] || _line_queue_one; }; then return 0; fi
    [ "$rc" -le 1 ] || { LINE_RESULT=gate; LINE_LOG="gate_width_ask rc ${rc}"; return 1; }
    _line_replaced "$2" "$1" "$3" "$4" && { LINE_RESULT=replaced; return 1; }
    sleep "$LINE_POLL"
  done
}
# THE VERDICT LINE: admitted= the admission instant, width= the landing's width at the start, promised= and actual=
# the gate's promise and measure, each `-` with no run behind it; asked= and behind= on a run the pass asked room for;
# tree= on a check's run; probe= on a whole run's bisect; reused= the commit it rests on.
_line_verdict_put() {  # <plan> <row> <commit> <suite> <result> <log> [<admitted epoch>] [<promised s>] [<actual s>]
  local tk="${_LINE_CHECK_ROW:-}"
  line_verdict_event "$1" "row=$2" "commit=$3" "suite=$4" "result=$5" "log=$6" "admitted=${7:--}" \
    ${LINE_ASKED:+"asked=$LINE_ASKED" "behind=${LINE_BEHIND:--}"} "width=${LINE_WIDTH:--}" "promised=${8:--}" "actual=${9:--}" \
    ${tk:+"tree=$(git rev-parse -q --verify "$3^{tree}")"} ${LINE_PROBE:+"probe=$LINE_PROBE"} \
    ${LINE_REUSED:+"reused=$LINE_REUSED"} \
    ${LINE_CARRIED:+"carried=$LINE_CARRIED"} \
    ${LINE_STARTS:+"starts=$LINE_STARTS"}
}
# THE PASS'S SUITES, in the order named: _LINE_DS the suite, _LINE_DP the pid (empty until started, `-` for a red
# judged from its log), _LINE_DR result file, _LINE_DL log, _LINE_DW width, _LINE_DA and _LINE_DB its ask's first
# instant and last refusal. _LINE_DK the next to start, _LINE_DH the next to take, _LINE_DN how many. _LINE_ASK: ask
# before the next start; _LINE_GRANT how many more the answer allows; _LINE_LIVE how many of ours ran then.
_line_drain_init() {
  _LINE_DS=(); _LINE_DP=(); _LINE_DR=(); _LINE_DL=(); _LINE_DW=(); _LINE_DA=(); _LINE_DB=(); _LINE_DH=0; _LINE_DK=0; _LINE_DN=0
  _LINE_ASK=1; _LINE_GRANT=0; _LINE_LIVE=0; _LINE_FIRST=""; _LINE_WHY=-; _LINE_LWAIT=0; LINE_ASKED=""
  LINE_SUITE=""   # read by a pass replaced before it takes a suite
}
_line_drain_add() {  # <suite>
  _LINE_DS[$_LINE_DN]="$1"; _LINE_DP[$_LINE_DN]=""; _LINE_DR[$_LINE_DN]=""; _LINE_DL[$_LINE_DN]=""; _LINE_DW[$_LINE_DN]=-
  _LINE_DN=$((_LINE_DN + 1))
}
_line_drain_took() { LINE_WIDTH="${_LINE_DW[$1]}"; LINE_ASKED="${_LINE_DA[$1]}"; LINE_BEHIND="${_LINE_DB[$1]}"; }   # <i> -> its verdict's facts
_line_drain_ended() {  # <i> -> 0 once that runner has ended: its result written, or its process gone
  grep -qE '^(rc|gate)=' "${_LINE_DR[$1]}" 2>/dev/null && return 0
  ! kill -0 "${_LINE_DP[$1]}" 2>/dev/null
}
_line_drain_live() {  # -> how many of the pass's runners have started and not ended
  local i="$_LINE_DH" n=0
  while [ "$i" -lt "$_LINE_DK" ]; do
    case "${_LINE_DP[$i]}" in ''|-) ;; *) _line_drain_ended "$i" || n=$((n + 1)) ;; esac
    i=$((i + 1))
  done
  printf '%s' "$n"
}
_line_drain_asking() {  # -> 0 while a runner the pass started has neither its admission line nor ended
  local i="$_LINE_DH"
  while [ "$i" -lt "$_LINE_DK" ]; do
    case "${_LINE_DP[$i]}" in
      ''|-) ;;
      *) grep -q '^admitted=' "${_LINE_DR[$i]}" 2>/dev/null || _line_drain_ended "$i" || return 0 ;;
    esac
    i=$((i + 1))
  done
  return 1
}
# THE NEXT RESULT: asks before the first runner, as each ends, and each poll while answered 0; starts as many as
# granted or queued; gives the first suite named whose run ended. Sets LINE_SUITE, LINE_RESULT (as `_line_prove`, or judge for a
# red already here) and LINE_LOG. rc 1 once all are taken.
_line_drain_next() {  # <plan> <rec> <row> <candidate> <cbase> <landing tree>
  local i p rc live f w
  while :; do
    if [ "$_LINE_DK" -lt "$_LINE_DN" ] && [ -n "$_LINE_ASK" ]; then
      _line_ask; rc=$?
      case $rc in
        0) _LINE_ASK=""
           [ "$_LINE_GRANT" -gt 0 ] || { _LINE_ASK=1; [ "$_LINE_WHY" != whole ] || _line_waiting "$3" whole
             ! _line_queue_one || _LINE_GRANT=1; } ;;
        1) : ;;
        *) LINE_SUITE="${_LINE_DS[$_LINE_DK]}"; LINE_RESULT=gate; LINE_LOG="gate_width_ask rc ${rc}"; return 0 ;;
      esac
    fi
    f="$_LINE_FIRST"; w="$_LINE_WHY"
    while [ "$_LINE_DK" -lt "$_LINE_DN" ]; do
      i="$_LINE_DK"
      _LINE_DL[$i]="$(_line_red_log "$2" "$3" "$4" "${_LINE_DS[$i]}")"
      if [ -n "${_LINE_DL[$i]}" ]; then _LINE_DP[$i]=-; _LINE_DK=$((i + 1)); continue; fi
      [ "$_LINE_GRANT" -gt 0 ] || break
      _line_watch "$4" "$5" || { LINE_SUITE="${_LINE_DS[$i]}"; return 0; }
      _LINE_DK=$((i + 1))
      _line_prove_start "$2" "$3" "$4" "$6" "${_LINE_DS[$i]}"
      _LINE_DP[$i]="$LINE_RP"; _LINE_DR[$i]="$LINE_RES"; _LINE_DL[$i]="$LINE_LOG"; _LINE_DW[$i]="$LINE_WIDTH"
      _LINE_DA[$i]="$f"; _LINE_DB[$i]="$w"; _LINE_FIRST=""; _LINE_WHY=-
      _LINE_GRANT=$((_LINE_GRANT - 1)); _LINE_LIVE=$((_LINE_LIVE + 1))
    done
    if [ "$_LINE_DH" -ge "$_LINE_DK" ]; then
      [ "$_LINE_DK" -lt "$_LINE_DN" ] || return 1
      if _line_replaced "$2" "$1" "$3" "$5"; then LINE_RESULT=replaced; return 0; fi
      sleep "$LINE_POLL"; continue
    fi
    i="$_LINE_DH"; p="${_LINE_DP[$i]}"
    LINE_SUITE="${_LINE_DS[$i]}"; LINE_LOG="${_LINE_DL[$i]}"
    if [ "$p" = - ]; then _LINE_DH=$((i + 1)); LINE_RESULT=judge; return 0; fi
    if _line_drain_ended "$i"; then
      wait "$p" 2>/dev/null; _LINE_DH=$((i + 1)); _LINE_ASK=1; _line_drain_took "$i"
      _line_prove_end "${_LINE_DR[$i]}" "${LINE_SUITE##*/}"; return 0
    fi
    # A run ended out of order frees its width too.
    live="$(_line_drain_live)"
    [ "$_LINE_DK" -ge "$_LINE_DN" ] || [ "$live" -ge "$_LINE_LIVE" ] || _LINE_ASK=1
    if _line_replaced "$2" "$1" "$3" "$5"; then LINE_RESULT=replaced; return 0; fi
    sleep "$LINE_POLL"
  done
}
# `await` lets each untaken runner end and writes its verdict, in order; `kill` writes an ended one's and stops the
# rest, an admitted run written `discarded`. An await whose base moves kills what is left.
_line_drain_stop() {  # kill|await <plan> <rec> <row> <candidate> <cbase>
  local how="$1" i p
  i="$_LINE_DH"
  while [ "$i" -lt "$_LINE_DK" ]; do
    p="${_LINE_DP[$i]}"
    case "$p" in ''|-) i=$((i + 1)); continue ;; esac
    while [ "$how" = await ] && ! _line_drain_ended "$i"; do
      if _line_replaced "$3" "$2" "$4" "$6"; then how=kill; break; fi
      sleep "$LINE_POLL"
    done
    LINE_LOG="${_LINE_DL[$i]}"; _line_drain_took "$i"
    if _line_drain_ended "$i"; then
      wait "$p" 2>/dev/null; _line_prove_end "${_LINE_DR[$i]}" "${_LINE_DS[$i]##*/}"
    else
      _line_prove_kill "$p" "${_LINE_DR[$i]}"
    fi
    case "$LINE_RESULT" in
      green|red|none|discarded) _line_verdict_put "$2" "$4" "$5" "${_LINE_DS[$i]}" "$LINE_RESULT" "$LINE_LOG" "$LINE_AT" "$LINE_PROMISED" "$LINE_ACTUAL" >/dev/null ;;
    esac
    i=$((i + 1))
  done
  _LINE_DH="$_LINE_DN"; _LINE_DK="$_LINE_DN"
}
# A path at its path; a bare name at `tests/<name>`, else the one tracked file of that name, else `tests/<name>`.
_line_suite_path() {  # <landing tree> <suite as the hand landing or the change names it> -> the suite's path in that tree
  local tree="$1" name="$2" f hit="" n=0
  case "$name" in */*) printf '%s\n' "$name"; return 0 ;; esac
  if [ ! -e "$tree/tests/$name" ]; then
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      hit="$f"; n=$((n + 1))
    done <<LINE_LS
$(git -C "$tree" ls-files -- "$name" "*/$name" 2>/dev/null)
LINE_LS
    [ "$n" -ne 1 ] || { printf '%s\n' "$hit"; return 0; }
  fi
  printf 'tests/%s\n' "$name"
}
# The runner, in its own `bash -c`: ask, run, sample the gate while the suite runs (a locked read raises the peak),
# end the request with the suite's code; stop the suite if the carrier is gone. It asks in this shell, since gate_end
# reads this shell's `times`, and from the landing tree, so no publish reads it as a run in the branch's checkout.
_line_runner() {  # <suite> <landing tree> <log> <result file> <carrier pid> [<landing key>] [<record>]
  local id="" rc p c s
  cd "$2" 2>/dev/null || :
  BIONIC_GATE_LANDING="${6:-}" BIONIC_GATE_RECORD="${7:-}" gate_ask_here line-id landing "$(_line_gate_key "$1")"; rc=$?
  id="$GATE_ASK_ID"
  [ "$rc" -eq 0 ] || { printf 'gate=%s\n' "$rc" > "$4"; return 0; }
  printf 'admitted=%s\nat=%s\npromised=%s\n' "$id" "$(_line_admitted_at "$id")" "$(_line_req_seconds "$id" promised)" > "$4"
  c="$(bionic_need checks.sh bionic_check_start_cost_us && bionic_check_start_cost_us)"
  [ -z "$c" ] || printf 'starts=%s\n' "$((c * 20 / 1000))" >> "$4"
  # stderr is closed, so a kill's notice is no line of ready's output. A suite under tests/ of a tree whose
  # tests/run.sh takes `--only` goes through that door. No checkout: `unstarted=`, rc 1.
  {
    p=""
    if [ -e "$2/.git" ]; then
      s="$(_line_suite_path "$2" "$1")"
      if [ "${s#tests/}" = "${s##*/}" ] && grep -qF -- --only "$2/tests/run.sh" 2>/dev/null; then
        BIONIC_SUITE_SCRUB="$DETACH_SCRUB" bionic_suite_start ${id:+--admit "$id"} "$2" tests/run.sh --only "${s#tests/}" > "$3" 2>&1 \
          && p="$BIONIC_SUITE_PID"
      else
        bionic_suite_start ${id:+--admit "$id"} "$2" "$s" > "$3" 2>&1 && p="$BIONIC_SUITE_PID"
      fi
    fi
    [ -n "$p" ] || { printf 'unstarted=1\n' >> "$4"; ( exit 1 ) & p=$!; }
    while kill -0 "$p" 2>/dev/null; do
      kill -0 "$5" 2>/dev/null || { _line_kill_tree "$p"; return 0; }
      sleep "$LINE_POLL"; gate_state >/dev/null 2>&1
    done
    wait "$p"; rc=$?
    gate_end "$id" "$rc" >/dev/null 2>&1
  } 2>/dev/null
  # actual= before rc=, so a reader that sees rc= sees its actual.
  printf 'actual=%s\nrc=%s\n' "$(_line_req_seconds "$id" actual)" "$rc" >> "$4"
}
# Last: the reader loads this file.
bionic_need reader.sh reader_kinds || :
