#!/bin/bash
# spawn-worktree.sh — makes, removes and lands the isolated trees parallel writers work in; whoever dispatches a
# parallel writer makes its tree. `usage` below states each verb; `drain <plan>` is the line's drainer, which ready
# and the watcher start detached.
# A create prints one line, only for what it read back (HEAD, branch, the link's target), and on any failure removes
# what it made. head= and base= are both full SHAs, so a reader sees they are equal without resolving anything; the
# dispatcher quotes the line into its ledger, and tests/spawn-worktree.test.sh pins it:
#   spawn-worktree: OK path=<abs> branch=<b> head=<sha> base=<sha>
# `create` plants <tree>/.bionic -> <main-root>/.bionic, so a plain relative write from the tree lands in the main
# checkout's state (hooks resolve it through `project_root` either way). The link stays out of every index, `land`
# refuses a range that commits it, and `remove` and `land` delete it.
# Paths resolve against the main checkout, never the cwd: `git worktree add` resolves a relative path against pwd,
# and a tree spawned from inside a tree would nest.
# Teardown is never automatic, never forces, and keeps the branch: whether it merges is the orchestrator's call.
# A landing's target is the bound plan's `working-branch:`; there is no target argument.
# `create --for <name>` records the tree (lib/worktree.sh owns the record and its readers) before the OK line; a named
# create that cannot record is refused before anything is made.

set -uo pipefail

PROG="spawn-worktree"

# lib/worktree.sh: refused only by the verbs that use it.
LIB_WORKTREE="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/lib/worktree.sh"

# lib/roots.sh, which every verb needs (`worktree_root`): loaded from beside this script only, and refused once here.
LIB_ROOTS="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/lib/roots.sh"
# shellcheck source=/dev/null
. "$LIB_ROOTS" 2>/dev/null || {
  printf '%s: FAIL reason=roots-library-missing path=%s\n' "spawn-worktree" "$LIB_ROOTS"
  exit 1
}

# Contract lines (OK, FAIL, REMOVED) go to stdout: they are the product, and a caller capturing stdout needs both.
contract() { printf '%s: %s\n' "$PROG" "$*"; }

usage() {
  cat <<'USAGE'
Usage:
  spawn-worktree.sh create <base-sha> <branch-name> [worktree-parent-dir] [--for <name>]
  spawn-worktree.sh remove <worktree-path>
  spawn-worktree.sh mark   <worktree-path> --for <name>
  spawn-worktree.sh land   <worktree-path> --by-hand --reason '<why>' [--suites <a,b> --green-at <commit> --log <path>]
  spawn-worktree.sh ready  [--within <seconds>]

create  makes the branch AND the worktree at exactly <base-sha>, verifies
        both, plants <worktree>/.bionic -> <main-root>/.bionic (D7; unless the
        branch already tracks something at that path), and prints one OK
        attestation line. Default parent: <main-root>/.worktrees. A relative
        parent resolves against the main root, never against pwd. A parent
        inside the checkout that git does not already ignore is added, once,
        to the repository's local info/exclude (never .gitignore), so the
        checkout does not read as dirty; remove and land leave that line.
        A planted link adds /.bionic there too, so git add -A in a tree
        never stages it. With
        --for <name>, also appends one workspace/v1 line for that agent to
        <main-root>/.bionic/tmp/workspaces-<session>.state (session from
        CLAUDE_CODE_SESSION_ID); refused, before anything is made, with no
        session or when the record could not be written. --for also writes
        the name, one line, to the tree's own git directory as bionic-agent,
        which the gate reads as who asks when no name is carried, and the
        tree's own record beside it as bionic-tree (its path, the session's
        bound plan, the row whose agent cell is <name>, the worker and the
        session), which ready and land read before any session's binding.
        Refused when the project's volume has less free space than the
        largest tree already there (disk-low, naming both figures in KB).
mark    re-dispatch: rewrites a linked tree's bionic-agent to <name>, so
        the successor row's suites ask the gate as it. Refused on the main
        checkout (not-a-linked-worktree) and on a name that would break the
        line (invalid-name).
remove  removes the worktree and KEEPS the branch, deleting the
        <worktree>/.bionic link first (the one create planted, or a legacy
        one an older bionic left).
land    a person's landing (the line lands a row with ready). With
        --by-hand --reason '<why>' it enters the row in the landing line,
        merges the tree's branch --no-ff onto what is ahead of it in a
        landing tree the tool owns, runs nothing, and fast-forwards the
        session's bound plan's working-branch to it under the line's one
        publish lock; then removes the tree, prunes, keeps the branch. The
        record's published line and the row's - T<n>: line carry the git
        user, the time and the reason. With --suites <a,b> --green-at
        <commit> --log <path>, all three or none, what the person says of
        the writer's run is recorded too: one green verdict per suite,
        keyed by that commit (one the row's head holds), its log that
        path; nothing is run for it. Reads the session from
        CLAUDE_CODE_SESSION_ID. Refuses, naming why, with no reason, no
        session or no bound plan, on a dirty or detached tree, on nothing
        to land, on a range that commits .bionic, and on a conflict; holds
        (HELD) while a run is live in the checkout that holds the branch,
        and stops (MOVED) when a real checkout moved. A bare land prints
        the two ways and exits 2.
ready   the writer's landing, run from the row's own tree. Refuses a tree
        that is dirty, detached or not ahead, and a range that commits
        .bionic (GUARD, exit 1), before any landing tree is taken. Enters
        the row in the line with the suites its launch line names
        (lands_on=), prints QUEUED and exits 0: the line's drainer, started
        detached when none lives, builds the candidate, runs each suite
        there through the gate and publishes when every one is green. Its
        words, LANDED and the acts owed, or RED with its log, CONFLICT and
        the others, go to the line's drain log. --within is accepted and
        bounds nothing: the call ends at once.
USAGE
}

# Exit 2 refused: a precondition said no and nothing was made. Exit 1 aborted: creation began, verification failed,
# and it was undone. Named apart from lib/refuse.sh's five-argument `refuse`.
_wt_refuse() { contract "FAIL reason=$1"; exit 2; }

main_root=""; wt=""; branch=""; created=0

cleanup_partial() {
  [ -n "$wt" ] || return 0
  # A link this create planted, or an older bionic's, would make git refuse the removal.
  if [ -L "${wt}/.bionic" ]; then rm -f "${wt}/.bionic"; fi
  if [ -n "$main_root" ] && [ -d "$wt" ]; then
    git -C "$main_root" worktree remove --force "$wt" >/dev/null 2>&1 || rm -rf "$wt"
    git -C "$main_root" worktree prune >/dev/null 2>&1
  fi
  if [ "$created" -eq 1 ] && [ -n "$main_root" ] && [ -n "$branch" ]; then
    git -C "$main_root" branch -D "$branch" >/dev/null 2>&1
  fi
  return 0
}

abort_created() {
  cleanup_partial
  contract "FAIL reason=$1"
  exit 1
}

# When a tree's parent lies inside the checkout and git does not ignore the tree, one anchored line (`/.worktrees/`)
# goes to the repository's local info/exclude, never a tracked file, so an open tree does not make the checkout read
# dirty; a planted link adds `/.bionic` there too, so `git add -A` never stages it. Once each; nothing for a parent
# outside the checkout or equal to its root (`/` would ignore everything). `remove` and `land` leave the lines.
# Best effort: the tree is already verified, so a failure is one stderr line, never a failed create.
tree_parent_line() {  # <main-root> <parent-abs> <tree-abs> -> the parent's anchored line, or nothing
  local root="$1" parent="$2" tree="$3" rel
  case "${parent}/" in "${root}/"*) ;; *) return 0 ;; esac
  rel="${parent#"${root}"}"; rel="${rel#/}"
  [ -n "$rel" ] || return 0
  # Ask about the tree itself, which exists by now, so a directory-only rule matches as status will.
  git -C "$root" check-ignore -q -- "${tree#"${root}"/}" 2>/dev/null && return 0
  # Glob metacharacters and spaces are escaped, so the line names the directory only.
  printf '/%s/' "$(printf '%s' "$rel" | sed -e 's/[][\*?]/\\&/g' -e 's/ /\\ /g')"
}

exclude_lines() {  # <main-root> <line or empty>... — appends each line the exclude file lacks
  local root="$1" line common exfile want="" said=""
  shift
  common=""; [ -d "$root" ] && common="$(git_common_dir "$root")"
  exfile="${common}/info/exclude"
  for line in "$@"; do
    [ -n "$line" ] || continue
    [ -f "$exfile" ] && grep -qxF -- "$line" "$exfile" 2>/dev/null && continue
    want="${want}${line}
"
    said="${said:+${said} and }${line}"
  done
  [ -n "$want" ] || return 0
  if [ -n "$common" ] && mkdir -p "${common}/info" 2>/dev/null \
     && { [ ! -s "$exfile" ] || [ -z "$(tail -c1 "$exfile")" ] || printf '\n' 2>/dev/null >> "$exfile"; } 2>/dev/null \
     && printf '%s' "$want" 2>/dev/null >> "$exfile"; then
    return 0
  fi
  printf '%s: warning: could not write %s; the main checkout will read as dirty while a tree is open. Ignore %s by hand in .gitignore or .git/info/exclude.\n' \
    "$PROG" "${exfile}" "$said" >&2
  return 0
}

# A new tree needs as much free space (KB, `df -Pk` at the main root) as the largest tree already there (`du -sk`,
# which does not follow the link). A figure that cannot be read refuses nothing. BIONIC_PROBE_DISK_FREE_KB and
# BIONIC_PROBE_TREE_KB plant the two figures.
disk_room_refusal() {  # <main-root> -> `disk-low free_kb=<n> largest_tree_kb=<n>`, or nothing
  local root="$1" free largest="${BIONIC_PROBE_TREE_KB:-}" p sz
  free="${BIONIC_PROBE_DISK_FREE_KB:-$(df -Pk "$root" 2>/dev/null | awk 'NR == 2 { print $4 }')}"
  case "$free" in ''|*[!0-9]*) return 0 ;; esac
  if [ -z "$largest" ]; then
    largest=0
    while IFS= read -r p; do
      [ -d "$p" ] || continue
      sz="$(du -sk "$p" 2>/dev/null | awk '{ print $1; exit }')"
      case "$sz" in ''|*[!0-9]*) continue ;; esac
      [ "$sz" -gt "$largest" ] && largest="$sz"
    done <<EOF
$(git -C "$root" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' | tail -n +2)
EOF
  fi
  case "$largest" in ''|*[!0-9]*) return 0 ;; esac
  [ "$free" -lt "$largest" ] && printf 'disk-low free_kb=%s largest_tree_kb=%s' "$free" "$largest"
  return 0
}

cmd_create() {
  local base="" parent="" name="" named=0 n=0 sid="" why="" tree_row="" row_field=""
  branch=""
  while [ $# -gt 0 ]; do
    if [ "$1" = "--for" ]; then
      [ $# -ge 2 ] || { usage >&2; _wt_refuse usage; }
      name="$2"; named=1; shift 2; continue
    fi
    n=$((n + 1))
    case "$n" in 1) base="$1" ;; 2) branch="$1" ;; 3) parent="$1" ;; esac
    shift
  done

  [ -n "$base" ] && [ -n "$branch" ] || { usage >&2; _wt_refuse usage; }

  is_repo . || _wt_refuse not-a-git-repo
  main_root="$(worktree_root)" || _wt_refuse repo-root-unresolvable
  [ -n "$main_root" ] || _wt_refuse repo-root-unresolvable

  # The state directory must exist first: a link to nothing would attest a field that names nothing.
  [ -d "$(bionic_root "$main_root")" ] || _wt_refuse no-bionic-dir

  # A named create that cannot record is refused here, before anything exists. The libraries load in subshells:
  # lib/worktree.sh's own `_wt_refuse` (return 2, REFUSED) would replace this file's (exit 2, FAIL).
  if [ "$named" -eq 1 ]; then
    [ -f "$LIB_WORKTREE" ] || _wt_refuse library-missing
    # shellcheck source=/dev/null
    sid="$( . "${LIB_WORKTREE%/*}/session.sh" 2>/dev/null && session_id 2>/dev/null )" || sid=""
    [ -n "$sid" ] || _wt_refuse no-session
    # shellcheck source=/dev/null
    why="$( . "$LIB_WORKTREE" 2>/dev/null || { printf 'library-unloadable'; exit 1; }
            worktree_workspace_refusal "$main_root" "$sid" "$name" )" || _wt_refuse "${why:-library-unloadable}"
    # The row the tree is for, from the name's brief; a name a row claims with no brief yet makes nothing.
    # shellcheck source=/dev/null
    tree_row="$( . "$LIB_WORKTREE" 2>/dev/null && worktree_tree_row "$main_root" "$sid" "$name" )"
    [ $? -ne 2 ] || _wt_refuse "brief-unrendered row=${tree_row} name=${name} — render the brief first: session-poker.sh brief ${tree_row%%,*} ${name}, then create again"
    # An integrate row lands as a record, by the tick, so a tree would hold its landing for good.
    # shellcheck source=/dev/null
    [ -z "$tree_row" ] || [ "$( . "$LIB_WORKTREE" 2>/dev/null && worktree_row_kind "$(_wt_workspace_plan "$main_root" "$sid")" "$tree_row" )" != integrate ] \
      || _wt_refuse "integrate-row row=${tree_row} kind=integrate name=${name} — an integrate row takes no tree: dispatch ${name} with none (no spawn-worktree.sh create), and the tick lands its record"
  fi

  local base_sha
  base_sha="$(git -C "$main_root" rev-parse --verify --quiet "${base}^{commit}" 2>/dev/null)"
  [ -n "$base_sha" ] || _wt_refuse base-not-a-commit

  git check-ref-format --branch "$branch" >/dev/null 2>&1 || _wt_refuse invalid-branch-name
  if git -C "$main_root" show-ref --verify --quiet "refs/heads/${branch}"; then
    _wt_refuse branch-exists
  fi

  why="$(disk_room_refusal "$main_root")"
  [ -z "$why" ] || _wt_refuse "$why"

  # `..` as a path component only: a name that merely contains dots escapes nothing.
  case "/${parent}/" in */../*) _wt_refuse parent-traversal ;; esac

  local parent_abs
  if [ -z "$parent" ]; then
    parent_abs="${main_root}/.worktrees"
  else
    case "$parent" in
      /*) parent_abs="$parent" ;;
      *)  parent_abs="${main_root}/${parent}" ;;
    esac
  fi
  mkdir -p "$parent_abs" 2>/dev/null || _wt_refuse parent-dir-uncreatable
  parent_abs="$(cd "$parent_abs" && pwd -P)" || _wt_refuse parent-dir-unresolvable

  # A slashed branch becomes a directory named for its last part; a collision is refused as an existing path.
  wt="${parent_abs}/${branch##*/}"
  if [ -e "$wt" ] || [ -L "$wt" ]; then _wt_refuse target-path-exists; fi

  created=1
  git -C "$main_root" worktree add --quiet -b "$branch" "$wt" "$base_sha" >/dev/null 2>&1 \
    || abort_created worktree-add-failed

  # Read everything back; nothing below is taken from an argument.
  local head
  head="$(git -C "$wt" rev-parse HEAD 2>/dev/null)"
  [ "$head" = "$base_sha" ] || abort_created head-mismatch
  [ "$(git -C "$wt" rev-parse --abbrev-ref HEAD 2>/dev/null)" = "$branch" ] \
    || abort_created branch-mismatch

  # Plant the link only when nothing is there: a `.bionic` the branch tracks, of any kind, is its own content.
  local alias_field=""
  if [ ! -e "${wt}/.bionic" ] && [ ! -L "${wt}/.bionic" ]; then
    local bionic_state resolved expected
    bionic_state="$(bionic_root "$main_root")"
    ln -s "$bionic_state" "${wt}/.bionic" 2>/dev/null || abort_created alias-uncreatable
    resolved="$(cd "${wt}/.bionic" 2>/dev/null && pwd -P)"
    expected="$(cd "$bionic_state" 2>/dev/null && pwd -P)"
    [ -n "$resolved" ] && [ "$resolved" = "$expected" ] || abort_created alias-mismatch
    alias_field=" alias=${resolved}"
  fi

  # The record, after everything was read back and before the line that attests it; a failure undoes the tree.
  if [ "$named" -eq 1 ]; then
    # shellcheck source=/dev/null
    why="$( . "$LIB_WORKTREE" 2>/dev/null || { printf 'library-unloadable'; exit 1; }
            worktree_record_workspace "$main_root" "$sid" "$name" "$wt" "$branch" "$base_sha" )" \
      || abort_created "${why:-workspace-unrecorded}"
    # shellcheck source=/dev/null
    why="$( . "$LIB_WORKTREE" 2>/dev/null || { printf 'library-unloadable'; exit 1; }
            worktree_mark "$wt" "$name" )" || abort_created "${why:-marker-unwritable}"
    # The tree's own record (plan, row, worker, session), read by every later landing before any binding.
    # shellcheck source=/dev/null
    why="$( . "$LIB_WORKTREE" 2>/dev/null || { printf 'library-unloadable'; exit 1; }
            worktree_record_tree "$main_root" "$sid" "$name" "$wt" )" || abort_created "${why:-tree-record-unwritable}"
    # The run's tree event for the brief's row; a tree that is no row's appends nothing and says so.
    if [ -n "$tree_row" ]; then
      # shellcheck source=/dev/null
      ( . "$LIB_WORKTREE" 2>/dev/null && worktree_tree_event "$main_root" "$sid" "$name" "$wt" "$branch" "$base_sha" "$tree_row" ) \
        >/dev/null 2>&1 || abort_created tree-event-unwritten
    fi
    row_field=" row=${tree_row:-none}"
  fi

  # After the tree is verified and recorded, so an aborted create leaves no exclude line; never fails the create.
  exclude_lines "$main_root" "$(tree_parent_line "$main_root" "$parent_abs" "$wt")" "${alias_field:+/.bionic}"

  contract "OK path=${wt} branch=${branch} head=${head} base=${base_sha}${alias_field}${row_field}"
}

# Re-dispatch: a linked tree handed to a successor row names the successor, so what it starts asks the gate as it
# (lib/worktree.sh `worktree_mark`). hooks/dispatch-preflight.sh calls it for a row that recorded a tree.
cmd_mark() {
  local target="" name="" named=0 why
  while [ $# -gt 0 ]; do
    if [ "$1" = "--for" ]; then
      [ $# -ge 2 ] || { usage >&2; _wt_refuse usage; }
      name="$2"; named=1; shift 2; continue
    fi
    [ -z "$target" ] || { usage >&2; _wt_refuse usage; }
    target="$1"; shift
  done
  [ -n "$target" ] && [ "$named" -eq 1 ] || { usage >&2; _wt_refuse usage; }
  [ -d "$target" ] || _wt_refuse no-such-worktree
  [ -f "${target}/.git" ] || _wt_refuse not-a-linked-worktree
  [ -f "$LIB_WORKTREE" ] || _wt_refuse library-missing
  local wt_abs; wt_abs="$(cd "$target" && pwd -P)" || _wt_refuse no-such-worktree
  # shellcheck source=/dev/null
  why="$( . "$LIB_WORKTREE" 2>/dev/null || { printf 'library-unloadable'; exit 1; }
          worktree_mark "$wt_abs" "$name" )" || _wt_refuse "${why:-marker-unwritable}"
  contract "OK marked=${wt_abs} for=${name}"
}

cmd_remove() {
  local target="${1:-}"
  [ -n "$target" ] || { usage >&2; _wt_refuse usage; }
  [ -d "$target" ] || _wt_refuse no-such-worktree

  # A linked tree's `.git` is a file, the main checkout's a directory: the guard against removing the main checkout.
  [ -f "${target}/.git" ] || _wt_refuse not-a-linked-worktree

  local wt_abs; wt_abs="$(cd "$target" && pwd -P)" || _wt_refuse no-such-worktree
  local wt_branch; wt_branch="$(git -C "$wt_abs" rev-parse --abbrev-ref HEAD 2>/dev/null)"
  [ -n "$wt_branch" ] || _wt_refuse worktree-head-unreadable

  local root; root="$(worktree_root "$wt_abs")"
  [ -n "$root" ] || _wt_refuse repo-root-unresolvable
  # The run the tree's own record names, read before the removal takes the record with the tree.
  local plan; plan="$( . "$LIB_WORKTREE" 2>/dev/null && _wt_tree_record_plan "$wt_abs" )"

  # The link would make git refuse the removal, so it goes first and is not put back.
  if [ -L "${wt_abs}/.bionic" ]; then
    rm -f "${wt_abs}/.bionic"
  fi

  if ! git -C "$root" worktree remove "$wt_abs" >/dev/null 2>&1; then
    _wt_refuse worktree-remove-refused
  fi

  # The row's tree goes with it: a row still reading a removed tree is skipped by the tick's landing for good.
  local sid; sid="$( . "${LIB_WORKTREE%/*}/session.sh" 2>/dev/null && session_id 2>/dev/null )" || sid=""
  # shellcheck source=/dev/null
  ( . "$LIB_WORKTREE" 2>/dev/null && worktree_tree_gone "$root" "$sid" "$wt_abs" "$plan" ) >/dev/null 2>&1 \
    || _wt_refuse "tree-event-unwritten path=${wt_abs} branch=${wt_branch} kept=yes — the tree is removed, but its row's tree event could not be written to the run's log, so the row still reads the tree: run /bionic:doctor for why the log refused it"

  # kept=yes is the contract: the branch outlives its tree, since the merge is the orchestrator's call.
  contract "REMOVED path=${wt_abs} branch=${wt_branch} kept=yes"
}

# A person's landing: the line's publish under its lock (lib/line.sh `line_land_by_hand`), recorded with who, when
# and why; the session (CLAUDE_CODE_SESSION_ID) names the bound plan and its working branch. Only the main thread may
# run it. A bare `land` names both ways and exits 2.
cmd_land() {
  local target="" by_hand=0 why="" suites="" at="" log="" lib_session sid root
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --by-hand) by_hand=1; shift ;;
      --reason) why="${2:-}"; shift; [ "$#" -gt 0 ] && shift ;;
      --reason=*) why="${1#--reason=}"; shift ;;
      --suites) suites="${2:-}"; shift; [ "$#" -gt 0 ] && shift ;;
      --suites=*) suites="${1#--suites=}"; shift ;;
      --green-at) at="${2:-}"; shift; [ "$#" -gt 0 ] && shift ;;
      --green-at=*) at="${1#--green-at=}"; shift ;;
      --log) log="${2:-}"; shift; [ "$#" -gt 0 ] && shift ;;
      --log=*) log="${1#--log=}"; shift ;;
      *) [ -n "$target" ] || target="$1"; shift ;;
    esac
  done
  if [ "$by_hand" != 1 ]; then
    printf '%s\n' "land: the line lands a row with \"ready\"; a person lands one with \"land <tree> --by-hand --reason '<why>'\""
    exit 2
  fi
  if [ ! -f "$LIB_WORKTREE" ]; then
    contract "REFUSED reason=library-missing path=${LIB_WORKTREE}"
    exit 2
  fi
  # shellcheck source=/dev/null
  . "$LIB_WORKTREE" || { contract "REFUSED reason=library-unloadable path=${LIB_WORKTREE}"; exit 2; }
  lib_session="${LIB_WORKTREE%/*}/session.sh"
  # shellcheck source=/dev/null
  . "$lib_session" 2>/dev/null || { contract "REFUSED reason=library-unloadable path=${lib_session}"; exit 2; }
  # shellcheck source=/dev/null
  . "${LIB_WORKTREE%/*}/line.sh" 2>/dev/null || { contract "REFUSED reason=library-unloadable path=${LIB_WORKTREE%/*}/line.sh"; exit 2; }
  sid="$(session_id 2>/dev/null)" || sid=""
  root="$(worktree_root "${target:-.}" 2>/dev/null)" || root="$(worktree_root 2>/dev/null)" || root=""
  WORKTREE_CONTRACT_PROG="$PROG" line_land_by_hand "$target" "$root" "$sid" "$why" "$suites" "$at" "$log"
  exit $?
}

# The writer's landing, run from the row's own tree: judges the tree once, enters the row in the line and makes sure
# the drainer (this script, `drain <plan>`, detached) runs. Exit 0 `QUEUED <row> <commit>`; 1 `GUARD` or a suite over
# the bar; 2 a refusal.
cmd_ready() {
  local within="" has_within=0 sid root tree self
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --within) has_within=1; within="${2:-}"; shift; [ "$#" -gt 0 ] && shift ;;
      --within=*) has_within=1; within="${1#--within=}"; shift ;;
      *) contract "REFUSED reason=usage arg=${1} — spawn-worktree.sh ready [--within <seconds>]"; exit 2 ;;
    esac
  done
  case "$has_within:$within" in
    1:|1:*[!0-9]*) contract "REFUSED reason=usage within=${within:-<none>} — --within takes whole seconds"; exit 2 ;;
  esac
  line_libs
  tree="$(git rev-parse --show-toplevel 2>/dev/null)" \
    || { contract "REFUSED reason=not-a-tree path=$(pwd -P) — run ready from the row's own tree"; exit 2; }
  sid="$(session_id 2>/dev/null)" || sid=""
  root="$(worktree_root "$tree" 2>/dev/null)" || root=""
  self="$(cd "$(dirname "$0")" 2>/dev/null && pwd -P)/$(basename "$0")"
  WORKTREE_CONTRACT_PROG="$PROG" line_ready "$tree" "$root" "$sid" "$within" "bash $(_wt_shquote "$self") drain" || exit $?
  # A queued row moves the head a running whole run proves.
  bionic_need units.sh units_void \
    && units_void "$LINE_RUN_PLAN" "$(_wt_proofs_row "$_WT_ROOT" "$LINE_RUN_PLAN" "$_WT_ABS")" "$_WT_ROOT" \
      "$(cd "${self%/*}/../hooks" 2>/dev/null && pwd -P)/session-poker.sh"
  exit 0
}
line_libs() {  # the libraries ready and drain run on, beside this script, or a refusal
  local lib
  for lib in "$LIB_WORKTREE" "${LIB_WORKTREE%/*}/session.sh" "${LIB_WORKTREE%/*}/line.sh"; do
    [ -f "$lib" ] || { contract "REFUSED reason=library-missing path=${lib}"; exit 2; }
    # shellcheck source=/dev/null
    . "$lib" 2>/dev/null || { contract "REFUSED reason=library-unloadable path=${lib}"; exit 2; }
  done
}
cmd_drain() {  # <plan>
  local self
  [ -n "${1:-}" ] || { contract "REFUSED reason=usage — spawn-worktree.sh drain <plan>"; exit 2; }
  line_libs
  self="$(cd "$(dirname "$0")" 2>/dev/null && pwd -P)/$(basename "$0")"
  WORKTREE_CONTRACT_PROG="$PROG" line_drain "$1" "bash $(_wt_shquote "$self") drain $(_wt_shquote "$1")"
  exit $?
}
cmd_check() {  # <plan> <row>
  local self
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || { contract "REFUSED reason=usage — spawn-worktree.sh check <plan> <row>"; exit 2; }
  line_libs
  self="$(cd "$(dirname "$0")" 2>/dev/null && pwd -P)/$(basename "$0")"
  WORKTREE_CONTRACT_PROG="$PROG" line_check "$1" "$2" "bash $(_wt_shquote "$self") check $(_wt_shquote "$1") $(_wt_shquote "$2")"
  exit $?
}

case "${1:-}" in
  create) shift; cmd_create "$@" ;;
  remove) shift; cmd_remove "$@" ;;
  mark)   shift; cmd_mark "$@" ;;
  land)   shift; cmd_land "$@" ;;
  ready)  shift; cmd_ready "$@" ;;
  drain)  shift; cmd_drain "$@" ;;
  check)  shift; cmd_check "$@" ;;
  -h|--help|help) usage; exit 0 ;;
  "") usage >&2; _wt_refuse usage ;;
  *) usage >&2; _wt_refuse unknown-verb ;;
esac
