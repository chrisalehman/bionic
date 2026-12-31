#!/bin/bash
# worktree.sh — the worktree lease: a spawned tree is a slot bound to the row that dispatched its writer. The
# landing line (lib/line.sh) judges a tree with `_wt_land_checks` and `_wt_busy_suite` and removes it after the
# publish; the tick only reads here (`worktree_lease_overruns`). Sourced, never executed; nothing runs at source
# time and nothing exits. `<tree>/.bionic` links to `<main-root>/.bionic`, so a relative write in a tree lands in
# the one project memory. No `--force` anywhere: git's refusal to discard uncommitted work keeps a writer's work.

# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# A soft load: a copy of this file read away from its directory still loads.
bionic_need time.sh _time_epoch || :
bionic_need roots.sh claude_home
bionic_need fields.sh line_field_v

# Physical path of a directory. No `realpath`: BSD's is flagless and some targets lack it.
_wt_abs() {  # <dir>
  [ -d "${1:-}" ] || return 1
  ( cd "$1" 2>/dev/null && pwd -P )
}

# The protected list has one home, git-argv.sh `git_branch_protected`, loaded on first use. 2 is unknowable: the caller refuses.
_wt_branch_protected() {  # <branch> -> 0 protected, 1 not, 2 unknowable
  bionic_need git-argv.sh git_branch_protected || return 2
  git_branch_protected "${1:-}"
}


# Each `<main-root>/.worktrees/*/.bionic` link not resolving to the main root's `.bionic`, one per line; a real
# directory is the branch's content and never listed.
worktree_legacy_links() {  # <main-root> -> <abs path> per line
  local root d link resolved expected
  root="$(_wt_abs "${1:-}")" || return 0
  [ -d "${root}/.worktrees" ] || return 0
  expected="$(cd "${root}/.bionic" 2>/dev/null && pwd -P)"
  for d in "${root}/.worktrees"/*; do
    [ -d "$d" ] || continue
    link="${d}/.bionic"
    [ -L "$link" ] || continue
    resolved="$(cd "$link" 2>/dev/null && pwd -P)"
    [ -n "$resolved" ] && [ "$resolved" = "$expected" ] && continue
    printf '%s\n' "$link"
  done
}

_wt_drop_legacy_link() {  # <worktree abs> -> 0 if one was deleted
  local link="${1:-}/.bionic"
  [ -L "$link" ] || return 1
  rm -f "$link" 2>/dev/null
  return 0
}

# Never merge under a running suite. `_wt_busy_suite` refuses on a gate request ADMITTED, NOT ENDED, with a live
# holder (lib/slots.sh `_slots_live`), whose `tree=` is the main or the target checkout (a writer's own tree never
# counts: every landing would wait on every writer); or on a `tests/run.sh` process, the runner alone, whose script
# or working directory lies in the root or the target. The store is lib/gate.sh's, spelled here so the gate is not
# loaded. What cannot be read (the store, a working directory) gives no opinion.

# Pids naming `tests/run.sh`; `pgrep -f` on macOS leaves out its ancestors, so a runner never sees itself.
_wt_suite_pids() {
  if command -v pgrep >/dev/null 2>&1; then
    pgrep -f -- 'tests/run\.sh' 2>/dev/null
    return 0
  fi
  ps -eo pid=,command= 2>/dev/null | awk '/tests\/run\.sh/ { print $1 }'
}

# `<pid> <cwd>` per readable pid: /proc, else one `lsof` for all (never with no pid: it would list every process).
_wt_proc_cwds() {  # <pid>...
  local pid list="" d
  [ "$#" -gt 0 ] || return 0
  if [ -e /proc/self/cwd ]; then
    for pid in "$@"; do
      d="$(readlink "/proc/${pid}/cwd" 2>/dev/null)" && [ -n "$d" ] && printf '%s %s\n' "$pid" "$d"
    done
    return 0
  fi
  command -v lsof >/dev/null 2>&1 || return 0
  for pid in "$@"; do list="${list:+${list},}${pid}"; done
  lsof -a -d cwd -Fn -p "$list" 2>/dev/null \
    | awk '/^p/ { p = substr($0, 2) } /^n/ && p != "" { print p " " substr($0, 2); p = "" }'
}

# 0 when <path> is the root or the target checkout, or under one: `create` can place a tree outside the root.
_wt_cwd_in_project() {  # <path> <main-root> [target-checkout]
  local cwd="${1:-}" root="${2:-}" co="${3:-}"
  [ -n "$cwd" ] && [ -n "$root" ] || return 1
  [ "$cwd" = "$root" ] && return 0
  case "$cwd/" in "$root"/*) return 0 ;; esac
  if [ -n "$co" ]; then
    [ "$cwd" = "$co" ] && return 0
    case "$cwd/" in "$co"/*) return 0 ;; esac
  fi
  return 1
}

# The script of a runner from its `ps` words: argv[0] ending `tests/run.sh`, or an interpreter whose first word past
# its options does. Options as bash and zsh read them: each `o`/`O` in a cluster takes the next word, a `c` or `s`
# means no script (a `zsh -c` mentioning the runner is none), `-`/`--` end them, `--rcfile`/`--init-file` take one.
_wt_runner_script() {  # <argv word>...
  local takes
  case "${1:-}" in *tests/run.sh) printf '%s' "$1"; return 0 ;; esac
  [ "$#" -gt 1 ] || return 1
  shift
  while [ "$#" -gt 0 ]; do
    case "$1" in
      -|--) shift; break ;;
      --rcfile|--init-file) shift 2 || return 1 ;;
      --*) shift ;;
      [-+]*[cs]*) return 1 ;;
      [-+]*) takes="${1//[!oO]/}"; shift $((1 + ${#takes})) || return 1 ;;
      *) break ;;
    esac
  done
  case "${1:-}" in *tests/run.sh) printf '%s' "$1"; return 0 ;; esac
  return 1
}

# <main-root> [target-checkout] -> `request=<id> key=<key> tree=<tree> holder=<pid>` for the first busy request; else 1.
_wt_busy_request() {
  local root="${1:-}" co="${2:-}" store f id l key tree holder adm ended
  [ -n "$root" ] || return 1
  bionic_need slots.sh _slots_live || return 1
  store="${BIONIC_GATE_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate}"
  for f in "$store"/requests/*; do
    id="${f##*/}"
    case "$id" in ''|*[!0-9]*) continue ;; esac
    key=''; tree=''; holder=''; adm=''; ended=''
    while IFS= read -r l || [ -n "$l" ]; do
      case "$l" in
        key=*) key="${l#key=}" ;;
        tree=*) tree="${l#tree=}" ;;
        holder=*) holder="${l#holder=}" ;;
        admitted=*) adm="${l#admitted=}" ;;
        ended=*) ended="${l#ended=}" ;;
      esac
    done < "$f" 2>/dev/null
    [ -n "$adm" ] && [ -z "$ended" ] && [ -n "$tree" ] || continue
    [ "$tree" = "$root" ] || { [ -n "$co" ] && [ "$tree" = "$co" ]; } || continue
    case "$holder" in *:*) : ;; *) continue ;; esac
    _slots_live "${holder%%:*}" "${holder#*:}" || continue
    printf 'request=%s key=%s tree=%s holder=%s' "$id" "$key" "$tree" "${holder%%:*}"
    return 0
  done
  return 1
}

# 0 printing the first busy request, else the first runner inside as `pid=<pid> cwd=<cwd|unreadable> script=<path>`;
# 1 when none. The script is made physical, so `/tmp` and `/private/tmp` compare; one resolving to no file is no
# runner. A runner inside a directory of the third argument (nested trees, one per line) is left out.
_wt_busy_suite() {  # <main-root> [target-checkout] [nested dirs left out] -> request=... | pid=... cwd=... script=...
  local root="${1:-}" co="${2:-}" out="${3:-}" pids cwds pid cmd cwd script dir x skip
  local -a words
  [ -n "$root" ] || return 1
  _wt_busy_request "$root" "$co" && return 0
  pids="$(_wt_suite_pids)"
  [ -n "$pids" ] || return 1
  # shellcheck disable=SC2086  # one pid per word, digits only
  cwds="$(_wt_proc_cwds $pids)"
  for pid in $pids; do
    case "$pid" in ''|*[!0-9]*) continue ;; esac
    cmd="$(ps -o command= -p "$pid" 2>/dev/null)"
    # Re-read: the pid may have exited or been reused since pgrep answered.
    case "$cmd" in *tests/run.sh*) : ;; *) continue ;; esac
    cwd="$(printf '%s\n' "$cwds" | awk -v p="$pid" '$1 == p { sub(/^[^ ]* /, ""); print; exit }')"
    read -r -a words <<< "$cmd"
    script="$(_wt_runner_script "${words[@]}")" || continue
    case "$script" in
      /*) : ;;
      *) [ -n "$cwd" ] || continue; script="${cwd}/${script}" ;;
    esac
    dir="$(cd "${script%/*}" 2>/dev/null && pwd -P)" || continue
    script="${dir}/${script##*/}"
    [ -f "$script" ] || continue
    if _wt_cwd_in_project "$script" "$root" "$co" || _wt_cwd_in_project "$cwd" "$root" "$co"; then
      skip=0
      while IFS= read -r x; do
        [ -n "$x" ] || continue
        if [ -n "$cwd" ]; then _wt_cwd_in_project "$cwd" "$x" && skip=1
        else _wt_cwd_in_project "$script" "$x" && skip=1; fi
        [ "$skip" = 1 ] && break
      done <<NESTED
$out
NESTED
      [ "$skip" = 1 ] && continue
      printf 'pid=%s cwd=%s script=%s' "$pid" "${cwd:-unreadable}" "$script"
      return 0
    fi
  done
  return 1
}

# The checks a landing shares, made before anything changes. The branch landed onto is never protected
# (hooks/protect-main.sh reads only a push), and the tree lies under `<main-root>/.worktrees/`, the only place this
# lease hands one out. The branch is never deleted: the tree is the lease, the branch the work.
_wt_say() { printf '%s: %s\n' "${WORKTREE_CONTRACT_PROG:-spawn-worktree}" "$*"; }
WT_REFUSED=""   # the last refusal
# The reasons that are rules, each asked once an act: a lift opens these. Any other names a thing the act lacks, is
# asked at more than one place of a landing, or guards what no undo restores: a protected branch, a tree's own changes.
WT_LIFTS=" past-judgment integrate-row unjudged goal-unverdicted disk-low brief-unrendered "
wt_lift() {  # <refusal> -> 0 a lift of its reason stands; 1 none, WT_LIFT_SAID what the refusal ends with
  WT_LIFT_SAID=""
  case "$WT_LIFTS" in *" ${1%% *} "*) ;; *) return 1 ;; esac
  bionic_need acts.sh lift_typed || return 1
  lift_typed "${1%% *}" || { WT_LIFT_SAID="${LIFT_SAID:+ · $LIFT_SAID}"; return 1; }
}
_wt_refuse() {
  local rc=2
  WT_REFUSED="$*"; ! wt_lift "$1" || rc=0; _wt_say "REFUSED reason=$*$WT_LIFT_SAID"
  [ "$rc" = 0 ] || return 2
  lift_arm 12
}

# <root> -> `<ref>TAB<path>` per checkout git lists, the main first, the ref `-` when detached; rc 1 when none.
_wt_checkouts() {
  local list line path="" ref="-" n=0
  list="$(git -C "${1:-}" worktree list --porcelain 2>/dev/null)" || return 1
  while IFS= read -r line; do
    case "$line" in
      "worktree "*)
        [ "$n" -gt 0 ] && printf '%s\t%s\n' "$ref" "$path"
        path="${line#worktree }"; ref="-"; n=$((n + 1)) ;;
      "branch "*) ref="${line#branch }" ;;
    esac
  done <<EOF
$list
EOF
  [ "$n" -gt 0 ] || return 1
  printf '%s\t%s\n' "$ref" "$path"
}

# The checkout holding <branch>, physical: 0 one (its path) · 1 none · 2 several (`worktree add --force`; the
# paths, space-separated) · 3 its directory cannot be entered (its path).
worktree_checkout_of() {  # <root> <branch>
  local want="refs/heads/${2:-}" ref path hits="" n=0 abs
  [ -n "${2:-}" ] || return 1
  while IFS=$'\t' read -r ref path; do
    [ "$ref" = "$want" ] || continue
    n=$((n + 1)); hits="${hits:+$hits }${path}"
  done <<EOF
$(_wt_checkouts "${1:-}")
EOF
  [ "$n" -eq 0 ] && return 1
  if [ "$n" -gt 1 ]; then printf '%s' "$hits"; return 2; fi
  abs="$(_wt_abs "$hits")" || { printf '%s' "$hits"; return 3; }
  printf '%s' "$abs"
}

# A committed `.bionic` never lands: merged, it replaces the project's ignored `.bionic` directory with a link to
# itself. A root entry is `.bionic` when it case-folds to it, on every disk, and names come from git's NUL streams.
# Refused in order: another kind (dir, link, file) at `.bionic` than the target has; then any add under `.bionic/`.
# What the target tracks there may change or go; a directory beside it under another spelling changes no kind.
_wt_bionic_named() {  # <root entry name> -> 0 when it case-folds to `.bionic`
  case "$1" in .[Bb][Ii][Oo][Nn][Ii][Cc]) return 0 ;; esac
  return 1
}
# <root> <rev> [spelling] -> "<kind> <spelling>" of the root entry folding to `.bionic` (or spelled so), kind
# dir|link|file|other; "other <first>" for two; "nothing".
_wt_bionic_kind() {
  local rec name kind="" n=0
  while IFS= read -r -d '' rec; do
    name="${rec#*$'\t'}"
    if [ -n "${3:-}" ]; then [ "$name" = "$3" ] || continue; else _wt_bionic_named "$name" || continue; fi
    n=$((n + 1))
    if [ "$n" -gt 1 ]; then kind="other ${kind#* }"; continue; fi
    case "${rec%% *}" in 040000) kind=dir ;; 120000) kind=link ;; 100644|100755) kind=file ;; *) kind=other ;; esac
    kind="${kind} ${name}"
  done < <(git -C "$1" ls-tree -z "$2" 2>/dev/null)
  printf '%s' "${kind:-nothing}"
}
_wt_bionic_beside() {  # <root> <rev> <spelling> -> the first other root entry folding to `.bionic` that is no directory
  local rec name
  while IFS= read -r -d '' rec; do
    name="${rec#*$'\t'}"
    [ "$name" != "$3" ] && _wt_bionic_named "$name" && [ "${rec%% *}" != 040000 ] && { printf '%s' "$name"; return 0; }
  done < <(git -C "$1" ls-tree -z "$2" 2>/dev/null)
  return 1
}
# 0 when the second kind differs, or is a link or file under another spelling (no add under it would show).
_wt_bionic_differs() {
  [ "${1%% *}" != "${2%% *}" ] && return 0
  case "${2%% *}" in link|file) [ "$1" != "$2" ] ;; *) return 1 ;; esac
}
# -> "<commit> <spelling>", the first commit that changed the kind | nothing
_wt_bionic_kind_changed() {
  local root="$1" was now at c
  was="$(_wt_bionic_kind "$root" "$2")"; now="$(_wt_bionic_kind "$root" "$3")"
  _wt_bionic_differs "$was" "$now" && [ "$now" != nothing ] && [ "${was%% *}:${now%% *}" != nothing:dir ] || return 1
  at="${now#* }"
  case "$was" in
    nothing|other*) : ;;
    *) if [ "$(_wt_bionic_kind "$root" "$3" "${was#* }")" = "$was" ]; then
         at="$(_wt_bionic_beside "$root" "$3" "${was#* }")" || return 1
       fi ;;
  esac
  for c in $(git -C "$root" rev-list --reverse "${2}..${3}" 2>/dev/null); do
    _wt_bionic_differs "$(_wt_bionic_kind "$root" "${c}^")" "$(_wt_bionic_kind "$root" "$c")" \
      && { printf '%s %s' "$c" "$at"; return 0; }
  done
  printf '%s %s' "$3" "$at"
}
# `--ignore-submodules=none`: `diff.ignoreSubmodules=all` would hide a gitlink added under `.bionic/`.
_wt_bionic_adds() {  # <root> <onto head> <tree head> -> every path the range adds, NUL-separated, as git stores it
  git -C "$1" diff --ignore-submodules=none --no-renames --diff-filter=A --name-only -z "$2" "$3" 2>/dev/null
}
_wt_bionic_first_add() {  # <root> <onto head> <tree head> -> the first path added under a root entry folding to `.bionic`, then `/`
  local p
  while IFS= read -r -d '' p; do
    case "$p" in */*) _wt_bionic_named "${p%%/*}" && { printf '%s/' "$p"; return 0; } ;; esac
  done < <(_wt_bionic_adds "$1" "$2" "$3")
  return 1
}
# By the entry: a submodule link names a commit absent here.
_wt_bionic_added_by() {  # <root> <onto head> <tree head> <path> -> the first commit of the range that added it | nothing
  local root="$1" c
  for c in $(git -C "$root" rev-list --reverse "${2}..${3}" 2>/dev/null); do
    git -C "$root" rev-parse --verify -q "${c}:${4}" >/dev/null 2>&1 && ! git -C "$root" rev-parse --verify -q "${c}^:${4}" >/dev/null 2>&1 \
      && { printf '%s' "$c"; return 0; }
  done
  return 1
}
# -> "<commit> <path>/" for a change of kind, else the first add; the `/` keeps a trailing newline through `$(...)`.
# An add no commit made is a path the target dropped: `dropped:<tree head>`.
_wt_bionic_committed() {
  local root="$1" onto_head="$2" head="$3" path commit
  commit="$(_wt_bionic_kind_changed "$root" "$onto_head" "$head")" && { printf '%s/' "$commit"; return 0; }
  path="$(_wt_bionic_first_add "$root" "$onto_head" "$head")" || return 1
  path="${path%/}"
  commit="$(_wt_bionic_added_by "$root" "$onto_head" "$head" "$path")" || commit="dropped:${head}"
  printf '%s %s/' "$commit" "$path"
}
# <name> -> the name C-quoted as `core.quotePath=true` prints it when it holds `"`, `\` or a control byte, so a
# refusal stays one line; else as it is.
_wt_cquote() {
  local LC_ALL=C s="$1" out='"' c i v
  case "$s" in *[\"\\]*|*[[:cntrl:]]*) : ;; *) printf '%s' "$s"; return 0 ;; esac
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      \"|\\) out="${out}\\${c}" ;;
      $'\a') out="${out}\\a" ;; $'\b') out="${out}\\b" ;; $'\t') out="${out}\\t" ;; $'\n') out="${out}\\n" ;;
      $'\v') out="${out}\\v" ;; $'\f') out="${out}\\f" ;; $'\r') out="${out}\\r" ;;
      *)
        printf -v v '%d' "'$c"; [ "$v" -ge 0 ] || v=$((v + 256))
        if [ "$v" -lt 32 ] || [ "$v" -ge 127 ]; then printf -v c '\\%03o' "$v"; fi
        out="${out}${c}" ;;
    esac
  done
  printf '%s"' "$out"
}
# <word> -> the word as a shell reads it back, on one line: bare, single-quoted, or `$'…'` with C escapes.
_wt_shquote() {
  local LC_ALL=C s="$1" out="\$'" c i v
  case "$s" in
    '') printf "''"; return 0 ;;
    *[!A-Za-z0-9_./@+:-]*) : ;;
    *) printf '%s' "$s"; return 0 ;;
  esac
  case "$s" in *\'*|*[[:cntrl:]]*) : ;; *) printf "'%s'" "$s"; return 0 ;; esac
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      \'|\\) out="${out}\\${c}" ;;
      $'\t') out="${out}\\t" ;; $'\n') out="${out}\\n" ;; $'\r') out="${out}\\r" ;;
      *)
        printf -v v '%d' "'$c"; [ "$v" -ge 0 ] || v=$((v + 256))
        if [ "$v" -lt 32 ] || [ "$v" -eq 127 ]; then printf -v c '\\%03o' "$v"; fi
        out="${out}${c}" ;;
    esac
  done
  printf "%s'" "$out"
}

# One `REFUSED reason=bionic-committed` line: the path, the commit (12 hex) and a fix that lands when followed. An
# add under a directory the target tracks takes that path alone out of the index (`rm -r --cached .bionic` would
# un-track the project's files there); else the whole entry goes, and what would read as dirt leaves the tree too.
_wt_bionic_left_dirty() {  # <tree abs> <entry> -> 0 when the entry, untracked, would read as dirt to land
  git -C "$1" check-ignore -q --no-index -- "$2" 2>/dev/null && return 1
  [ "$2" = .bionic ] && [ -L "${1}/.bionic" ] && return 1
  return 0
}
# A path the target dropped: untracked in the tree too, both sides delete it, so the fix is to merge the target.
_wt_refuse_bionic() {  # <tree abs> <branch> <onto> <commit | dropped:<head>> <path> <target's kind at .bionic>
  local entry="${5%%/*}" commit="${4#dropped:}" path fix spec="$5"
  path="$(_wt_cquote "$5")"; fix="rm -r --cached ${entry}"
  case "$5" in *[][*?\\]*) spec=":(literal)$5" ;; esac
  if [ "$commit" != "$4" ]; then fix="merge $(_wt_shquote "$3")"
  elif [ "$5" != "$entry" ] && [ "${6%% *}" = dir ]; then
    fix="rm --cached $(_wt_shquote "$spec"), move $(_wt_shquote "$5") out of the tree, commit"
  elif _wt_bionic_left_dirty "$1" "$entry"; then fix="${fix}, move ${entry} out of the tree, commit"
  else fix="${fix}, commit"; fi
  _wt_refuse "bionic-committed path=${path} commit=${commit:0:12} branch=${2} onto=${3} fix='git -C $(_wt_shquote "$1") ${fix}, say ready again' — a committed .bionic, merged, replaces the project's .bionic directory; nothing is merged, the tree is kept"
}

# In order: a linked tree in the farm, a branch to land onto, unprotected, a plan not past judgment, the tree on a
# branch, clean, ahead. <need checkout> 0 admits a branch no checkout holds (`update-ref`). Sets _WT_ABS, _WT_ROOT,
# _WT_BRANCH.
_wt_land_checks() {  # <tree> <onto> <plan or empty> <need checkout 1|0> -> 0, or 2 having refused
  local target="${1:-}" onto="${2:-}" plan="${3:-}" wt_abs root co rc judged_cur branch dirt ahead row kind
  _WT_ABS=""; _WT_ROOT=""; _WT_BRANCH=""
  [ -n "$target" ] && [ -d "$target" ] || { _wt_refuse "no-such-worktree path=${target:-<none>}"; return 2; }
  # A linked tree's `.git` is a file; the main checkout's is a directory.
  [ -f "${target}/.git" ] || { _wt_refuse "not-a-linked-worktree path=${target}"; return 2; }

  wt_abs="$(_wt_abs "$target")" || { _wt_refuse "no-such-worktree path=${target}"; return 2; }
  root="$(worktree_root "$wt_abs")" || { _wt_refuse "repo-root-unresolvable path=${wt_abs}"; return 2; }
  [ -n "$root" ] || { _wt_refuse "repo-root-unresolvable path=${wt_abs}"; return 2; }

  # A segment test: the slash keeps `.worktrees-decoy` out, the `?*` the farm itself.
  case "$wt_abs" in
    "${root}/.worktrees/"?*) : ;;
    *) _wt_refuse "outside-worktrees path=${wt_abs} root=${root}"; return 2 ;;
  esac

  [ -n "$onto" ] || { _wt_refuse "onto-missing path=${wt_abs}"; return 2; }
  git -C "$root" show-ref --verify --quiet "refs/heads/${onto}" \
    || { _wt_refuse "onto-unknown branch=${onto} root=${root}"; return 2; }
  co="$(worktree_checkout_of "$root" "$onto")"; rc=$?
  case $rc in
    0) : ;;
    1) [ "${4:-1}" = 0 ] || { _wt_refuse "onto-not-checked-out branch=${onto} root=${root}"; return 2; }; co="" ;;
    2) _wt_refuse "onto-ambiguous branch=${onto} checkouts=${co// /,}"; return 2 ;;
    *) _wt_refuse "onto-checkout-unresolvable branch=${onto} checkout=${co}"; return 2 ;;
  esac
  _wt_branch_protected "$onto"
  case $? in
    0) _wt_refuse "protected-branch branch=${onto} checkout=${co:-<none>}"; return 2 ;;
    2) _wt_refuse "protected-branch-unknowable branch=${onto} checkout=${co:-<none>}"; return 2 ;;
  esac

  # From `current: 8` the run is judged at the working head, so nothing lands until the step is set back, save a
  # fix born of a failing review the judge reads (lib/line.sh `line_born_failing`, when loaded), or a correction past the merge.
  if [ -n "$plan" ]; then
    judged_cur="$(_wt_plan_current "$plan")" || {
      _wt_refuse "place-unreadable plan=${plan} — $(bionic_unread "the run's step"), so whether it was judged for integration is not known; land again once the run's facts read"; return 2; }
    case "${judged_cur%[ab]}" in
      8|9) row="$(_wt_proofs_row "$root" "$plan" "$wt_abs")" && kind="$(worktree_row_kind "$plan" "$row")" || kind=""
           [ "$kind" = integrate ] && {
           _wt_refuse "integrate-row row=${row} kind=integrate path=${wt_abs} — an integrate row lands as a record, never through ready: remove its tree (spawn-worktree.sh remove ${wt_abs}), and once its writer ends with its contract met the tick lands the row (session-poker.sh tick)"; return 2; }
           { [ "$kind" = correction ] && bionic_need line.sh line_merge_seen && line_merge_seen "$plan" "$root" >/dev/null; } \
           || { declare -F line_born_failing >/dev/null 2>&1 && line_born_failing "$plan" "$root" "$wt_abs"; } || {
           _wt_refuse "past-judgment why=current-${judged_cur} plan=${plan} — the run has been judged for integration at current: ${judged_cur}, and a landing would move the working branch past the head that was judged; set the step back (session-poker.sh current 7), land again"; return 2; } ;;
    esac
  fi

  branch="$(git -C "$wt_abs" rev-parse --abbrev-ref HEAD 2>/dev/null)"
  [ -n "$branch" ] && [ "$branch" != "HEAD" ] || { _wt_refuse "worktree-head-unreadable path=${wt_abs}"; return 2; }

  # The record link is not work.
  dirt="$(_wt_piece_dirt "$wt_abs")"
  if [ -n "$dirt" ]; then
    _wt_refuse "dirty-tree path=${wt_abs} branch=${branch}"; return 2
  fi

  ahead="$(git -C "$root" rev-list --count "refs/heads/${onto}..${branch}" 2>/dev/null)"
  case "$ahead" in ''|*[!0-9]*) _wt_refuse "branch-unreadable branch=${branch}"; return 2 ;; esac
  if [ "$ahead" -eq 0 ]; then
    _wt_refuse "nothing-to-land branch=${branch} onto=${onto}"; return 2
  fi
  _WT_ABS="$wt_abs"; _WT_ROOT="$root"; _WT_BRANCH="$branch"
  return 0
}

# -> the files of `release-check-files:` (git glob pathspecs from the root) that <base>..<head> changes,
# comma-joined; 1 when none or none declared. It informs and gates nothing.
_wt_check_judge() {  # <repo dir> <base> <head> -> <path>[,<path>]
  local decl w ch root
  local -a spec=() words=()
  root="$(worktree_root "$1")" || root="$1"
  decl="$(config_value "$root" release-check-files "" 2>/dev/null)"
  read -r -a words <<< "$decl"
  for w in "${words[@]+"${words[@]}"}"; do spec+=(":(top,glob)$w"); done
  [ "${#spec[@]}" -gt 0 ] || return 1
  ch="$(git -C "$1" diff --name-only "$2" "$3" -- "${spec[@]}" 2>/dev/null)" || return 1
  [ -n "$ch" ] || return 1
  printf '%s\n' "$ch" | LC_ALL=C sort | paste -sd, -
}

_rb_tags() {
  git -C "$1" for-each-ref --merged "$2" --format="%(refname:strip=2)|%(objectname)|%(*objectname)|%(ahead-behind:$3)" refs/tags 2>/dev/null && return
  local t c n
  git -C "$1" tag --merged "$2" 2>/dev/null | while IFS= read -r t; do
    c="$(git -C "$1" rev-parse --verify -q "refs/tags/$t^{commit}" 2>/dev/null)" && git -C "$1" merge-base --is-ancestor "$c" "$3" 2>/dev/null \
      && n="$(git -C "$1" rev-list --count "$c..$3" 2>/dev/null)" && printf '%s|%s||0 %s\n' "$t" "$c" "$n"
  done
}
# release_base <plan> <checkout> <head> — sets RB_BASE, the release range's 40-hex start: the nearest tag reachable
# from the plan's `integration-branch:` that is a proper ancestor of <head>, else its `base-sha:`, moved to the
# run's standing judge event (the person's words to `check-from`) when that is a proper ancestor. Sets RB_FROM (from
# where), RB_IB and RB_BS (for a refusal), RB_RELEASE (the base without the judge) and RB_WORD; 1 when none.
release_base() {
  local plan="$1" co="$2" head="$3" t tc pc tn best="" jw
  RB_BASE=""; RB_FROM=""; RB_BS=""; RB_IB=""; RB_RELEASE=""; RB_WORD=""
  bionic_need run.sh _run_lines
  bionic_need plan.sh plan_integration_branch && bionic_need proof.sh proof_plan_base || return 1
  jw="$(bionic_need reader.sh reader_log_in && reader_main "$plan" judge 2>/dev/null)" || jw=""
  RB_IB="$(plan_integration_branch "$plan")"
  if [ -n "$RB_IB" ]; then
    while IFS='|' read -r t tc pc tn; do
      tc="${pc:-$tc}"
      [ -n "$t" ] && [ "$tc" != "$head" ] && [ "${tn%% *}" = 0 ] || continue
      tn="${tn#* }"
      if [ -z "$best" ] || [ "$tn" -lt "$best" ]; then
        best="$tn"; RB_BASE="$tc"; RB_FROM="tag $t on $RB_IB"
      fi
    done <<RB_TAGS
$(_rb_tags "$co" "refs/heads/$RB_IB" "$head")
RB_TAGS
  fi
  if [ -z "$RB_BASE" ]; then
    RB_BS="$(proof_plan_base "$plan" "$co")"
    [ -z "$RB_BS" ] || RB_BASE="$(git -C "$co" rev-parse --verify -q "$RB_BS^{commit}" 2>/dev/null)"
    RB_FROM="base-sha $RB_BS"
  fi
  RB_RELEASE="$RB_BASE"
  tc="$(printf '%s\n' "$jw" | sed -n 's/^head=//p')"
  case "$tc" in *[!0-9a-f]*) tc="" ;; esac
  if [ -n "$tc" ] && [ "$tc" != "$head" ] && git -C "$co" merge-base --is-ancestor "$tc" "$head" 2>/dev/null; then
    RB_WORD="$(printf '%s\n' "$jw" | sed -n 's/^by=//p')'s word \"$(printf '%s\n' "$jw" | sed -n 's/^said=//p')\""
    RB_BASE="$tc"; RB_FROM="the judge ${tc:0:12}, set by ${RB_WORD}"
  fi
  [ -n "$RB_BASE" ]
}

# The one runner of `release-check:`, or <key>'s command, as the judge holds it: <judge>, else
# `release_base`, else <base> (WT_CHECK_FROM), in a landing tree. Words split on blanks, no glob; one under
# <root> is read inside the tree. Exports BIONIC_CHECK_PROJECT, _BASE, _HEAD, _TREE, _BRANCH and
# _RELEASE. Sets WT_CHECK_CMD, _OUT, _RC, _JUDGE, _FROM, _DIR, _BEFORE (<tree>'s changes before the check) and _LEFT.
worktree_check_run() {  # <root> <plan> <judge> <base> <head> [<tree>] [<branch>] [<key>] -> 0 ran · 1 none declared · 2 not run
  local root="$1" plan="$2" judge="$3" base="$4" head="$5" tree="${6:-}" branch="${7:-}" lt rp rel=""
  WT_CHECK_OUT=""; WT_CHECK_RC=0; WT_CHECK_JUDGE=""; WT_CHECK_FROM=""; WT_CHECK_DIR=""; WT_CHECK_LEFT=""; WT_CHECK_BEFORE=""
  WT_CHECK_CMD="$(config_value "$root" "${8:-release-check}" "" 2>/dev/null)"
  [ -n "$WT_CHECK_CMD" ] || return 1
  if [ -n "$judge" ]; then
    WT_CHECK_FROM="named by the caller"
    ! release_base "$plan" "$root" "$head" || rel="$RB_RELEASE"
  elif release_base "$plan" "$root" "$head"; then
    judge="$RB_BASE"; WT_CHECK_FROM="$RB_FROM"; rel="$RB_RELEASE"
  else
    judge="$base"; WT_CHECK_FROM="the range's base: the plan names no tag and no base-sha"
  fi
  WT_CHECK_JUDGE="$(git -C "$root" rev-parse --verify -q "${judge}^{commit}" 2>/dev/null)" \
    || { WT_CHECK_OUT="the judge ${judge:-<none>} is no commit in ${root}"; return 2; }
  lt="$(landing_tree_take "$root")" || { WT_CHECK_OUT="no landing tree can be taken under ${root}"; return 2; }
  if ! landing_tree_point "$lt" "$WT_CHECK_JUDGE"; then
    landing_tree_free "$lt"
    WT_CHECK_OUT="the landing tree ${lt} cannot be checked out at the judge ${WT_CHECK_JUDGE}"; return 2
  fi
  WT_CHECK_DIR="$lt"; rp="$(_wt_abs "$root")"
  [ -z "$tree" ] || WT_CHECK_BEFORE="$(_wt_piece_dirt "$tree")"
  WT_CHECK_OUT="$(cd "$lt" 2>/dev/null || exit 1
    set -f; set --
    # shellcheck disable=SC2086  # the configured command is meant to split on blanks
    for w in $WT_CHECK_CMD; do
      # Each arm opens with `(`: bash 3.2 reads an unopened arm's `)` inside `$( )` as the substitution's end.
      case "$w" in
        ("${root%/}"/*) w="${lt}/${w#"${root%/}"/}" ;;
        ("${rp:-/nonexistent}"/*) w="${lt}/${w#"$rp"/}" ;;
      esac
      set -- "$@" "$w"
    done
    # The hold holds the reads of the one command that opened it (lib/proof.sh), never the project: the check runs the
    # code of the judge, and a hold handed to it would fold its facts with the reader of the head being judged.
    # No quote mark in a comment here: bash 3.2 reads one inside a command substitution as a quote opened.
    unset BIONIC_HELD
    export BIONIC_CHECK_PROJECT="$root" BIONIC_CHECK_BASE="$base" BIONIC_CHECK_HEAD="$head" BIONIC_CHECK_TREE="${tree:-$lt}"
    [ -z "$rel" ] || export BIONIC_CHECK_RELEASE="$rel"
    [ -z "$branch" ] || export BIONIC_CHECK_BRANCH="$branch"
    exec "$@" </dev/null 2>&1)"; WT_CHECK_RC=$?
  [ -z "$tree" ] || WT_CHECK_LEFT="$(_wt_check_left "$lt" "$WT_CHECK_JUDGE" "$tree")"
  landing_tree_free "$lt"
  return 0
}

# The door's run of the check over <base>..<head>: 0 passed, <writer tree> as found, or none declared; 1 refused, each
# `overrun: … · past` line an ask; 2 not run. WT_CHECK_PARTS: the parts its `refused-by:` lines name.
# WT_CHECK_FAIL: its first failure line, else the last.
_wt_release_check() {  # <root> <plan> <base> <head> <writer tree> <branch> <onto> [<row>]
  local root="$1" plan="$2" onto_head="$3" head="$4" wt_abs="$5" branch="$6" onto="$7" rc left said judged queued
  WT_CHECK_PARTS=""; WT_CHECK_FAIL=""
  worktree_check_run "$root" "$plan" "" "$onto_head" "$head" "$wt_abs"; rc=$?
  case "$rc" in
    1) return 0 ;;
    2) _wt_refuse "check-unrun why=release-check branch=${branch} onto=${onto} base=${onto_head} head=${head} — the project's declared release-check (${WT_CHECK_CMD}) cannot be run as the release base holds it: ${WT_CHECK_OUT}; nothing is merged"; return 2 ;;
  esac
  left="$WT_CHECK_LEFT"; judged="judged-by=${WT_CHECK_JUDGE:0:12}"
  if [ "$WT_CHECK_RC" -ne 0 ]; then
    [ -z "$WT_CHECK_OUT" ] || printf '%s\n' "$WT_CHECK_OUT" >&2
    WT_CHECK_PARTS="$(printf '%s\n' "$WT_CHECK_OUT" | sed -n 's/^refused-by: \([A-Za-z0-9_-]\{1,\}\)$/\1/p')"
    WT_CHECK_FAIL="$(printf '%s\n' "$WT_CHECK_OUT" | awk '/^refused-by: / || !NF { next } { l = $0 } /^(release-check|FAIL): / { exit } END { print l }')"
    _wt_overruns "$root" "$plan" "${8:-}" past
    _wt_refuse "check-failed why=release-check rc=${WT_CHECK_RC} branch=${branch} base=${onto_head} head=${head}${left:+ ${left}} ${judged} — the project's declared release-check (${WT_CHECK_CMD}), run as the judge ${WT_CHECK_JUDGE:0:12} holds it (${WT_CHECK_FROM}), fails over this landing's range${left:+ and left changes, named before judged-by}; fix what it names on ${branch}${left:+, put back what it changed}, re-run its suites, land again"; return 1
  fi
  if [ -n "$left" ]; then
    # A check that moves or dirties what it was handed leaves the merge on something it did not judge.
    said=""
    case " $left" in *" head_was="*) said="moved the judge's landing tree ${WT_CHECK_DIR} off the judge (git -C ${WT_CHECK_DIR} reflog -2)" ;; esac
    case " $left" in *" paths="*) said="${said:+${said}; }left tracked files changed in the judge's landing tree ${WT_CHECK_DIR}" ;; esac
    queued=""
    case " $left" in *" piece_paths="*) if [ -n "$WT_CHECK_BEFORE" ]; then queued=1; else said="${said:+${said}; }changed the piece's checkout ${wt_abs} (git -C ${wt_abs} status)"; fi ;; esac
    [ -z "$said" ] || said="the project's declared release-check (${WT_CHECK_CMD}) ${said}"
    [ -z "$queued" ] || said="${said:+${said}; }the piece's checkout ${wt_abs} changed after it was queued (git -C ${wt_abs} status)"
    _wt_refuse "check-dirtied why=release-check checkout=${WT_CHECK_DIR} ${left} branch=${branch} ${judged} — ${said}, and nothing is merged; put back what changed, make the check change nothing, land again"; return 1
  fi
  return 0
}
worktree_overrun_event() {  # <root> <plan> <budget> <n> <amount> <row>
  local rec
  rec="$(_wt_proofs_path "$1" "$2")" && _wt_log_put "$rec" overrun "budget=$3" "n=$4" "amount=$5" "row=${6:--}"
}
# The ask proposes the least rule letting it in, at two figures. Its title names the row, `of <row>`, whose landing or
# drop settles it (`_owed_settled`).
_wt_overruns() {  # <root> <plan> <row> <within|past> [<check's lines>]
  local b n a r p s o
  printf '%s\n' "${5-$WT_CHECK_OUT}" | LC_ALL=C sed -n "s|^overrun: \([a-z][a-z]*\) \([0-9][0-9]*\)/\([0-9][0-9]*\) · $4 \([0-9][0-9]*\)\$|\1 \2 \3 \4|p" \
    | while read -r b n a r; do
      if [ "$4" = within ]; then worktree_overrun_event "$1" "$2" "$b" "$n" "$a" "${3:-}"
      elif [ -n "${3:-}" ] && bionic_need owed.sh owed_open; then
        o="$(owed_budget_row "budget:$b" "$2" "$1")"
        if [ -z "$o" ] || [ "$o" = "$3" ]; then
          p=$((10#$n - 10#$a)) s=1; while [ "$p" -ge $((s * 100)) ]; do s=$((s * 10)); done; p=$(( (p + s - 1) / s * s ))
          OWED_ROOT="$1" OWED_PLAN="$2" owed_open --answers - "budget:$b" "budget: $b of $3" \
            "$b $n/$a at the landing of $3, past its rule of $r over: nothing landed; approve raise overrun-$b --to $p --adds <minutes> lets $3 in" \
            "$b of $3 to $p" >/dev/null 2>&1
        fi
        OWED_ROOT="$1" OWED_PLAN="$2" owed_said "budget:$b" || :
      fi
    done
  return 0
}

# <root> <plan> -> the run's log in the project's docs root.
_wt_proofs_path() {
  local slug
  bionic_need proof.sh proof_plan_slug && bionic_need reader.sh reader_log_in && slug="$(proof_plan_slug "${2:-}")" || return 1
  printf '%s' "$(reader_log_in "$(docs_root "$1")/record/$slug")"
}

# A Tasks `worktree` cell as the tree it names, joined to <root> when relative; rc 1 for `-` or `—`.
_wt_cell_tree() {  # <root> <cell>
  local cell="${2:-}"
  while :; do
    case "$cell" in ./*) cell="${cell#./}" ;; */) cell="${cell%/}" ;; *) break ;; esac
  done
  case "$cell" in ''|-|—) return 1 ;; /*) printf '%s' "$cell" ;; *) printf '%s/%s' "${1%/}" "$cell" ;; esac
}
_wt_proofs_row() {  # <root> <plan> <tree abs> -> <row id> | nothing
  local rec cell id
  bionic_need units.sh units_rows || return 1
  while IFS= read -r rec; do
    cell="$(_wt_cell_tree "$1" "$(units_field "$rec" worktree)")" || continue
    if [ "$cell" = "$3" ]; then
      # White space would break the `key=value` grammar.
      id="$(units_field "$rec" id)"
      case "$id" in *[[:space:]]*) return 1 ;; esac
      printf '%s\n' "$id"; return 0
    fi
  done <<EOF
$(units_rows "$2" 2>/dev/null)
EOF
  return 1
}

# 0 when the record is a regular file or absent and its directory is writable, proved by a private file made and
# removed there; the record itself is never opened.
_wt_proofs_prove() {  # <record path> -> 0 writable, 1 not
  local mine
  [ ! -L "$1" ] || return 1
  if [ -e "$1" ]; then [ -f "$1" ] && [ -w "$1" ] || return 1; fi
  mkdir -p "${1%/*}" 2>/dev/null || return 1
  _wt_proofs_private "$1" || return 1
  rm -f "$BIONIC_NEW"
}

# An exclusive create beside the record (lib/root.sh `bionic_new`); one a killed append left is never read.
_wt_proofs_private() {  # <record path> -> 0 with BIONIC_NEW naming the new empty file; 1 when none was made
  bionic_need root.sh bionic_new && bionic_new "${1%/*}/.${1##*/}"
}

# The append is one write and needs no lock: the block, written whole to a private file, goes to the record in one
# `dd` write(2) on an append descriptor, which a local filesystem places whole. Only a regular file or nothing is
# opened, a block over 1 MiB is refused, and the append is good on exit 0, one record out, the block's bytes, and a
# record grown by at least the block; a record not ending in a line break gets one first (`_wt_proofs_cut`). Each
# failure is `proofs=unwritten`, with `_WT_PROOFS_SAW` saying why.
_WT_PROOFS_SAW=""

# 0 when the last byte is no line break and stays so a twentieth of a second on (another append may be half done).
_wt_proofs_cut() {  # <record path> -> 0 cut, 1 not
  local n=0 a b
  while [ "$n" -lt 5 ]; do
    [ -s "$1" ] && [ -n "$(tail -c 1 "$1" 2>/dev/null)" ] || return 1
    a="$(wc -c < "$1" 2>/dev/null)"; sleep 0.05; b="$(wc -c < "$1" 2>/dev/null)"
    [ "$a" = "$b" ] && [ -n "$(tail -c 1 "$1" 2>/dev/null)" ] && return 0
    n=$((n + 1))
  done
  return 1
}

# Through lib/log.sh `log_append`; RUN_LOG is never exported.
_wt_log_put() {  # <record or log path> <event type> <key=value>... -> 0 appended, 1 not (proofs=unwritten)
  local log
  _WT_PROOFS_SAW=""
  bionic_need reader.sh reader_log_in && log="$(reader_log_in "${1%/*}")" || { _WT_PROOFS_SAW="$(bionic_unloaded lib/reader.sh)"; return 1; }
  shift
  bionic_need log.sh log_append || { _WT_PROOFS_SAW="$(bionic_unloaded lib/log.sh)"; return 1; }
  RUN_LOG="$log" log_append "$@" && return 0
  _WT_PROOFS_SAW="${_WT_PROOFS_SAW:-the appender of the log refused the line}"
  return 1
}

_wt_proofs_write() {  # <file> <text> -> 0 appended, 1 not (the proofs=unwritten case)
  local block="$2" priv size before after said rc lead="" nl='
'
  _WT_PROOFS_SAW=""
  if [ -L "$1" ] || { [ -e "$1" ] && [ ! -f "$1" ]; }; then _WT_PROOFS_SAW="the record's path is not a regular file"; return 1; fi
  ! _wt_proofs_cut "$1" || lead="$nl"
  _wt_proofs_private "$1" || { _WT_PROOFS_SAW="no private file could be made beside the record"; return 1; }
  priv="$BIONIC_NEW"
  { printf '%s%s\n' "$lead" "$block" >| "$priv"; } 2>/dev/null || { rm -f "$priv"; _WT_PROOFS_SAW="$(bionic_unwritten "the private file")"; return 1; }
  size="$(wc -c < "$priv" 2>/dev/null)"; size="${size//[!0-9]/}"
  before=0; [ ! -e "$1" ] || { before="$(wc -c < "$1" 2>/dev/null)"; before="${before//[!0-9]/}"; }
  if [ -z "$size" ] || [ -z "$before" ]; then rm -f "$priv"; _WT_PROOFS_SAW="the block or the record could not be measured"; return 1; fi
  if [ "$size" -gt 1048576 ]; then rm -f "$priv"; _WT_PROOFS_SAW="the block is ${size} bytes, over the one write of 1048576"; return 1; fi
  if [ -L "$1" ] || { [ -e "$1" ] && [ ! -f "$1" ]; }; then rm -f "$priv"; _WT_PROOFS_SAW="the record's path is not a regular file"; return 1; fi
  said="$(LC_ALL=C dd if="$priv" bs=1048576 2>&1 >> "$1")"; rc=$?
  after="$(wc -c < "$1" 2>/dev/null)"; after="${after//[!0-9]/}"
  rm -f "$priv"
  [ "$rc" -eq 0 ] || { _WT_PROOFS_SAW="dd exit ${rc}: ${said//${nl}/; }"; return 1; }
  case "$said" in
    *"${nl}0+1 records out${nl}${size} bytes"*|*"${nl}1+0 records out${nl}${size} bytes"*)
      [ "${after:-0}" -ge $((before + size)) ] && return 0
      _WT_PROOFS_SAW="the record is ${after:-0} bytes after the append, short of ${before} plus the block's ${size} bytes"; return 1 ;;
  esac
  _WT_PROOFS_SAW="dd: ${said//${nl}/; }"
  return 1
}

# The debt's writers: a declared red is owed when `line_publish` wrote it to the run's log (lib/proof.sh
# `proof_debts` reads these); a void names a debt whose merge failed or was undone.
#   run/v1|ev=admitted|id=<id>|row=<row|—>|branch=<b>|head=<40-hex>|suite=<suite>|token=<token>|at=<ISO-UTC>
#   run/v1|ev=void|id=<id>|branch=<b>|why=<merge-failed|merge-undone|publish-failed>|at=<ISO-UTC>
_wt_debt_write() {  # <record or log> <id> <row> <branch> <head> <suite> <token> -> 0 written, 1 not
  _wt_log_put "$1" admitted "id=${2}" "row=${3:-—}" "branch=${4}" "head=${5}" "suite=${6}" "token=${7}"
}
_wt_debt_void() {  # <record or log> <id> <branch> <why> -> 0 written, 1 not
  _wt_log_put "$1" void "id=${2}" "branch=${3}" "why=${4}"
}
_wt_proofs_put() {  # <record> <line> -> 0 appended, 1 not (proofs=unwritten)
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _wt_proofs_write "$1" "$2"
}

# Porcelain lines, untracked included, less the record link's `?? .bionic`.
_wt_piece_dirt() {  # <tree abs> -> porcelain lines | nothing
  local d
  d="$(git -C "$1" status --porcelain 2>/dev/null)"
  [ -L "${1}/.bionic" ] && d="$(printf '%s\n' "$d" | grep -vxF '?? .bionic')"
  printf '%s' "$d"
}

# What the check left changed, as refusal fields: `head_was= head_now=`, `paths=`, `piece_paths=`; nothing when none.
_wt_check_left() {  # <target checkout> <its HEAD before the check> <tree abs> -> fields | nothing
  local now out="" d
  now="$(git -C "$1" rev-parse --verify --quiet HEAD 2>/dev/null)"
  if [ "$now" != "$2" ]; then
    out="head_was=$(git -C "$1" rev-parse --short "$2" 2>/dev/null || printf '%s' "${2:-<none>}")"
    out="${out} head_now=$(git -C "$1" rev-parse --short "$now" 2>/dev/null || printf '%s' "${now:-<none>}")"
  fi
  d="$(git -C "$1" status --porcelain --untracked-files=no 2>/dev/null)"
  [ -z "$d" ] || out="${out:+${out} }paths=$(_wt_dirty_paths "$d")"
  d="$(_wt_piece_dirt "$3")"
  [ -z "$d" ] || out="${out:+${out} }piece_paths=$(_wt_dirty_paths "$d")"
  printf '%s' "$out"
}

# -> the paths, comma-joined, the first five and `+<n> more`.
_wt_dirty_paths() {  # <porcelain lines>
  printf '%s\n' "$1" | awk 'NF { n++; if (n <= 5) out = out (n > 1 ? "," : "") substr($0, 4) }
    END { printf "%s", out; if (n > 5) printf ",+%d more", n - 5 }'
}

# Landing trees: the tool's own detached checkouts, outside `.worktrees/`, each held while `<tree>.held` names a live
# `<pid>:<start>` (lib/slots.sh), a dead hold cleared under the reap lock. Reused; no agent writes in one.
_wt_landing_dir() { printf '%s/.bionic/tmp/landing' "${1%/}"; }   # <root>
_wt_hold_alive() {  # <hold file> -> 0 while its `<pid>:<start>` lives
  local h="" p now
  { read -r h < "$1"; } 2>/dev/null
  p="${h%%:*}"
  case "$p" in ''|*[!0-9]*) return 1 ;; esac
  bionic_need slots.sh _slots_since || return 0
  _slots_alive "$p" || return 1
  now="$(_slots_since "$p")"
  [ -z "$now" ] || [ "${h#*:}" = "$now" ]
}
landing_tree_take() {  # <root> -> a free landing tree's path, now held by this shell's process
  local root="${1:-}" dir n=1 t me tries=0
  [ -d "$root" ] || return 1
  dir="$(_wt_landing_dir "$root")"
  mkdir -p "$dir" 2>/dev/null || return 1
  bionic_need slots.sh _slots_since || return 1
  me="$$:$(_slots_since "$$")"
  while :; do
    t="${dir}/${n}"
    if ( set -C; printf '%s\n' "$me" > "${t}.held" ) 2>/dev/null; then break; fi
    if ! _wt_hold_alive "${t}.held"; then
      if mkdir "${dir}/.reap" 2>/dev/null; then
        _wt_hold_alive "${t}.held" || rm -f "${t}.held"
        rmdir "${dir}/.reap" 2>/dev/null
        continue
      fi
      # A reaper killed mid-reap leaves `.reap`: cleared at a minute old.
      [ -z "$(find "${dir}/.reap" -maxdepth 0 -mmin +1 2>/dev/null)" ] || rmdir "${dir}/.reap" 2>/dev/null
      tries=$((tries + 1)); [ "$tries" -lt 200 ] || return 1
      sleep 0.05; continue
    fi
    n=$((n + 1))
  done
  if [ ! -e "${t}/.git" ]; then
    rm -rf "$t" 2>/dev/null; git -C "$root" worktree prune >/dev/null 2>&1
    git -C "$root" worktree add --quiet --detach "$t" >/dev/null 2>&1 || { rm -f "${t}.held"; return 1; }
  fi
  printf '%s' "$t"
}
landing_tree_point() {  # <tree> <commit> -> 0 once the tree is detached at <commit>, clean
  local t="${1:-}" c="${2:-}"
  [ -n "$t" ] && [ -n "$c" ] && [ -e "${t}/.git" ] || return 1
  git -C "$t" merge --abort >/dev/null 2>&1
  git -C "$t" reset -q --hard >/dev/null 2>&1
  git -C "$t" clean -qfd >/dev/null 2>&1
  git -C "$t" checkout -q --detach "$c" >/dev/null 2>&1
}
# Without `.bionic`, which a project may track: an independent reader sees no notes of the run.
landing_tree_code() {  # <root> <commit> -> a held tree
  local t
  t="$(landing_tree_take "$1")" || return 1
  landing_tree_point "$t" "$2" && rm -rf "$t/.bionic" || { landing_tree_free "$t"; return 1; }
  printf '%s' "$t"
}
landing_tree_free() { rm -f "${1:-/nonexistent}.held"; }   # <tree> — the hold removed

# Drops the record link, removes the tree (git refuses one with changes) and prunes; the link put back on a refusal.
# rc 1 when git refused.
_wt_tree_remove() {  # <tree abs> <root>
  local wt="$1" root="$2" link_to plan gd stamps=""
  link_to="$(readlink "${wt}/.bionic" 2>/dev/null)"
  plan="$(_wt_tree_record_plan "$wt")"
  # The tree's door stamps move to the common git dir: they are read by the commit they name.
  gd="$(git -C "$wt" rev-parse --absolute-git-dir 2>/dev/null)" && [ -f "$gd/bionic-stamps" ] && stamps="$(cat "$gd/bionic-stamps")"
  _wt_drop_legacy_link "$wt" || :
  if ! git -C "$root" worktree remove "$wt" >/dev/null 2>&1; then
    [ -n "$link_to" ] && [ ! -e "${wt}/.bionic" ] && ln -s "$link_to" "${wt}/.bionic" 2>/dev/null
    return 1
  fi
  [ -z "$stamps" ] || printf '%s\n' "$stamps" >> "$(git -C "$root" rev-parse --absolute-git-dir)/bionic-stamps" 2>/dev/null || :
  git -C "$root" worktree prune >/dev/null 2>&1
  # Best effort: the tree is gone, and the landing it ended stands.
  [ -z "$plan" ] || worktree_tree_gone "$root" "" "$wt" "$plan" >/dev/null 2>&1 || :
}

_wt_hand_remove() {  # <tree abs> <root> <branch> <onto> <checkout> <published> <the run log it was written to>
  local wt="$1"
  _wt_tree_remove "$wt" "$2" || { _wt_refuse "worktree-remove-refused path=${wt} merged=${6}"; return 2; }
  _wt_say "LANDED branch=${3} onto=${4} checkout=${5} merge=${6} removed=${wt} proofs=${7}"
}

# Removes a linked tree of <root> whose head is in <landed commit>, never the branch; prints why it kept it.
# rc 0 removed · 1 no tree there · 2 kept.
worktree_remove_landed() {  # <root> <tree> <landed commit> -> 0 · 1 · 2
  local root="${1:-}" wt head c linked=""
  wt="$(_wt_abs "${2:-}" 2>/dev/null)" || return 1
  while IFS= read -r c; do
    [ "$(_wt_abs "$c" 2>/dev/null)" = "$wt" ] && linked=1
  done <<EOF
$(_wt_checkouts "$root" | tail -n +2 | cut -f2)
EOF
  [ -n "$linked" ] || { printf 'it is not a linked tree of %s' "$root"; return 2; }
  head="$(git -C "$wt" rev-parse --verify -q HEAD 2>/dev/null)" || { bionic_unread 'its head'; return 2; }
  git -C "$root" merge-base --is-ancestor "$head" "$3" 2>/dev/null \
    || { printf 'its head %.12s is not in the landed commit %.12s' "$head" "$3"; return 2; }
  _wt_tree_remove "$wt" "$root" || { printf 'git worktree remove refused it (changes in the tree?)'; return 2; }
}

# <plan> -> the run's step (lib/fill.sh); 1 when it cannot be read.
_wt_plan_current() {
  bionic_need fill.sh _fill_current_load || return 1
  fill_current_forget
  _fill_current_load "$1" || return 1
  printf '%s' "$_FILL_CURRENT_VALUE"
}

# The last `status=intended` roster row whose <key>= is <value> that no poker verb wrote (no `amended=`,
# `extended=`, `held=` or `adopted_from=`); 1 when none.
_wt_launch_row() {  # <roster> <key> <value> -> the line; 1 when none
  local roster="${1:-}" row
  [ -n "$3" ] && [ -f "$roster" ] && [ ! -L "$roster" ] || return 1
  row="$(awk -v k="|${2}=${3}|" '
    index($0, "roster-state/") != 1 { next }
    index($0 "|", k) && index($0, "|status=intended|") \
      && !index($0, "|amended=") && !index($0, "|extended=") && !index($0, "|held=") && !index($0, "|adopted_from=") { last = $0 }
    END { if (last != "") print last }' "$roster" 2>/dev/null)"
  [ -n "$row" ] || return 1
  printf '%s\n' "$row"
}

# A tree still standing after its row was discharged, reported only. The roster holds no tree path, so
# `.worktrees/<dir>` is the row `W-<DIR>` uppercased, or `<dir>`.

_wt_field() { line_field "$@"; }  # <line> <key>

# Discharged: acked, or MET, CLOSED or WAIVED by `state=` or `status=`.
_wt_discharged() {  # <line>
  local v
  line_field_v v "$1" acked
  [ "$v" = "yes" ] && return 0
  line_field_v v "$1" state
  case "$v" in MET|CLOSED|WAIVED) return 0 ;; esac
  line_field_v v "$1" status
  case "$v" in MET|CLOSED|WAIVED) return 0 ;; esac
  return 1
}

_wt_row_discharged() {  # <file> <row name>
  local line name
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    case "$line" in '#'*) continue ;; esac
    line_field_v name "$line" name
    [ "$name" = "$2" ] || continue
    _wt_discharged "$line" && return 0
  done < "$1"
  return 1
}

worktree_lease_overruns() {  # <main-root> <verdict-or-roster-file> -> <path>\t<row-id>
  local root="" file="${2:-}" d base id
  root="$(_wt_abs "${1:-}")" || return 0
  [ -n "$root" ] || return 0
  [ -f "$file" ] || return 0
  [ -d "${root}/.worktrees" ] || return 0
  for d in "${root}/.worktrees"/*; do
    [ -d "$d" ] || continue
    base="${d##*/}"
    id="W-$(printf '%s' "$base" | tr '[:lower:]' '[:upper:]')"
    if _wt_row_discharged "$file" "$id"; then
      printf '%s\t%s\n' "$d" "$id"
    elif _wt_row_discharged "$file" "$base"; then
      printf '%s\t%s\n' "$d" "$base"
    fi
  done
}

# The tree a row holds, by that convention.
worktree_for_row() {  # <main-root> <row name> -> path (whether or not it exists)
  printf '%s/.worktrees/%s' "${1%/}" "$(printf '%s' "${2#W-}" | tr '[:upper:]' '[:lower:]')"
}

# Workspaces: `spawn-worktree.sh create --for <name>` appends to `<main-root>/.bionic/tmp/workspaces-<sid>.state`
#   workspace/v1|session=<sid>|name=<agent name>|path=<absolute tree>|branch=<branch>|base=<sha>|plan=<absolute plan or none>|at=<ISO-UTC>
# and the readers answer from that file alone, the last line that counts winning. A line counts only when git lists
# its path, spelled exactly, as a linked tree that resolves physically to it and is not the main checkout or above
# it. A symlinked `.bionic`, `.bionic/tmp` or file is refused. Status: 0 an answer, 1 nothing recorded, 2 refused.

WORKSPACE_SCHEMA="workspace/v1"

# <root> <sid> -> the file; rc 1 when the session id cannot name one (lib/run.sh `engaged_marker_path`'s rule).
_wt_workspaces_file() {  # <root> <sid>
  local root="${1:-}" sid="${2:-}"
  [ -n "$root" ] && [ -n "$sid" ] || return 1
  [ "$sid" = "unknown" ] && return 1
  case "$sid" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/workspaces-%s.state' "${root%/}" "$sid"
}

_wt_workspaces_unlinked() {  # <root> <file> -> 0 when no level of the path is a symlink
  [ ! -L "${1%/}/.bionic" ] && [ ! -L "${1%/}/.bionic/tmp" ] && [ ! -L "$2" ]
}

_wt_workspace_value_bad() {  # <value>
  case "${1:-}" in ''|*'|'*|*$'\n'*|*$'\r'*) return 0 ;; esac
  return 1
}

# The session's bound plan, or `none`; never the root's newest run, which is somebody else's.
_wt_workspace_plan() {  # <root> <sid>
  local p
  bionic_need run.sh session_plan || return 1
  p="$(session_plan "$1" "$2" 2>/dev/null)" || p=""
  case "$p" in /*) printf '%s' "$p" ;; *) printf 'none' ;; esac
}

# Silent rc 0, or the reason and rc 1. `create` asks before it makes anything, and the append asks again.
worktree_workspace_refusal() {  # <root> <sid> <name>
  local f
  _wt_workspace_value_bad "${3:-}" && { printf 'invalid-name'; return 1; }
  f="$(_wt_workspaces_file "${1:-}" "${2:-}")" || { printf 'invalid-session'; return 1; }
  _wt_workspaces_unlinked "$1" "$f" || { printf 'workspace-file-symlinked'; return 1; }
  [ ! -e "$f" ] || [ -f "$f" ] || { printf 'workspace-file-unwritable'; return 1; }
  return 0
}

# Silent rc 0, or the reason and rc 1.
worktree_record_workspace() {  # <root> <sid> <name> <abs tree> <branch> <base sha>
  local root="${1:-}" sid="${2:-}" name="${3:-}" path="${4:-}" branch="${5:-}" base="${6:-}" f plan v
  worktree_workspace_refusal "$root" "$sid" "$name" || return 1
  f="$(_wt_workspaces_file "$root" "$sid")"
  case "$path" in /*) : ;; *) printf 'workspace-path-not-absolute'; return 1 ;; esac
  plan="$(_wt_workspace_plan "$root" "$sid")" || { printf 'run-library-unloadable'; return 1; }
  for v in "$path" "$branch" "$base" "$plan"; do
    _wt_workspace_value_bad "$v" && { printf 'workspace-field-unrecordable'; return 1; }
  done
  mkdir -p "${f%/*}" 2>/dev/null || { printf 'workspace-file-unwritable'; return 1; }
  _wt_workspaces_unlinked "$root" "$f" || { printf 'workspace-file-symlinked'; return 1; }
  printf '%s|session=%s|name=%s|path=%s|branch=%s|base=%s|plan=%s|at=%s\n' \
    "$WORKSPACE_SCHEMA" "$sid" "$name" "$path" "$branch" "$base" "$plan" \
    "$(iso_now)" >> "$f" 2>/dev/null \
    || { printf 'workspace-file-unwritable'; return 1; }
}

# The writer's name in the tree's own `<git-dir>/bionic-agent`, never the main checkout's, gone with the tree;
# lib/gate.sh reads it. Renamed over. Silent rc 0, or the reason and rc 1.
worktree_mark() {  # <tree> <name>
  local tree="${1:-}" name="${2:-}" gd
  _wt_workspace_value_bad "$name" && { printf 'invalid-name'; return 1; }
  gd="$(git_linked_dir "$tree")"
  case $? in 0) ;; 2) printf 'not-a-linked-worktree'; return 1 ;; *) printf 'not-a-tree'; return 1 ;; esac
  BIONIC_NEW=""
  { bionic_need root.sh bionic_new && bionic_new "$gd/bionic-agent" && printf '%s\n' "$name" >| "$BIONIC_NEW" \
    && mv -f "$BIONIC_NEW" "$gd/bionic-agent"; } 2>/dev/null \
    || { [ -z "$BIONIC_NEW" ] || rm -f "$BIONIC_NEW"; printf 'marker-unwritable'; return 1; }
}

# <tree> -> the name its marker holds; rc 1 when none.
worktree_marker() {  # <tree>
  local gd m=""
  gd="$(git -C "${1:-}" rev-parse --absolute-git-dir 2>/dev/null)" && [ -f "$gd/bionic-agent" ] || return 1
  IFS= read -r m < "$gd/bionic-agent" || [ -n "$m" ] || return 1
  [ -n "$m" ] && printf '%s' "$m"
}

# The tree's own record, `<git-dir>/bionic-tree`, lasting as long as the tree; a record naming another path is none:
#   tree/v1|path=<abs tree>|plan=<abs plan or none>|row=<id or ->|worker=<name>|spawned-by=<session>|at=<ISO-UTC>
TREE_RECORD_SCHEMA="tree/v1"

_wt_tree_record_file() {  # <tree> -> <its own git-dir>/bionic-tree; rc 1 when <tree> is no linked tree
  local gd
  gd="$(git_linked_dir "${1:-}")" || return 1
  printf '%s/bionic-tree' "$gd"
}

# The Tasks row whose <column> cell is <value>, as units_rows prints it; rc 1 when none.
_wt_row_where() {  # <plan> <column> <value>
  local rec
  [ -n "${3:-}" ] && [ -f "${1:-}" ] && bionic_need units.sh units_rows || return 1
  while IFS= read -r rec; do
    [ -n "$rec" ] && [ "$(units_field "$rec" "$2")" = "$3" ] || continue
    printf '%s\n' "$rec"; return 0
  done <<EOF
$(units_rows "$1" 2>/dev/null)
EOF
  return 1
}

# Silent rc 0, or the reason and rc 1.
worktree_record_tree() {  # <root> <sid> <name> <abs tree>
  local root="${1:-}" sid="${2:-}" name="${3:-}" tree="${4:-}" f plan row="" rec v
  f="$(_wt_tree_record_file "$tree")" || { printf 'not-a-linked-worktree'; return 1; }
  plan="$(_wt_workspace_plan "$root" "$sid")" || { printf 'run-library-unloadable'; return 1; }
  [ "$plan" = none ] || ! bionic_need units.sh units_rows || { rec="$(_wt_row_where "$plan" agent "$name")" && row="$(units_field "$rec" id)"; }
  case "$row" in ''|*[[:space:]]*) row=- ;; esac
  for v in "$tree" "$plan" "$row" "$name" "$sid"; do
    _wt_workspace_value_bad "$v" && { printf 'tree-field-unrecordable'; return 1; }
  done
  BIONIC_NEW=""
  { bionic_need root.sh bionic_new && bionic_new "$f" \
    && printf '%s|path=%s|plan=%s|row=%s|worker=%s|spawned-by=%s|at=%s\n' "$TREE_RECORD_SCHEMA" \
       "$tree" "$plan" "$row" "$name" "$sid" "$(iso_now)" >| "$BIONIC_NEW" \
    && mv -f "$BIONIC_NEW" "$f"; } 2>/dev/null \
    || { [ -z "$BIONIC_NEW" ] || rm -f "$BIONIC_NEW"; printf 'tree-record-unwritable'; return 1; }
}

# <root> <sid> <name> -> the row of the name's brief, rc 0; rc 1 for no row's; the rows the name claims
# (lib/fill.sh `fill_row_launched`) and rc 2 when it has no brief, which `create` refuses.
worktree_tree_row() {
  local root="${1:-}" name="${3:-}" plan rec id hits=""
  plan="$(_wt_workspace_plan "$root" "${2:-}")" && [ "$plan" != none ] || return 1
  rec="$(_wt_proofs_path "$root" "$plan")" || return 1
  rec="${rec%/*}"
  if [ -f "$rec/briefs/$name.md" ]; then
    if bionic_need brief.sh brief_file_read; then
      brief_file_read "$root" "$rec/briefs/$name.md"
      if [ -n "$BRIEF_FILE_ROW" ] && [ "$BRIEF_FILE_NAME" = "$name" ]; then printf '%s' "$BRIEF_FILE_ROW"; return 0; fi
    fi
  fi
  bionic_need fill.sh fill_row_launched && bionic_need units.sh units_rows || return 1
  for id in $(units_rows "$plan" 2>/dev/null | cut -f1); do
    fill_row_launched "$id" "$name" && hits="${hits:+$hits,}$id"
  done
  [ -n "$hits" ] || return 1
  printf '%s' "$hits"; return 2
}
worktree_row_kind() {  # <plan> <row> -> the row's kind cell; nothing, rc 1, for a row the plan lacks
  local rec
  bionic_need units.sh units_rows && rec="$(_wt_row_where "${1:-}" id "${2:-}")" || return 1
  units_field "$rec" kind
}
# <root> <sid> <name> <abs tree | empty> <branch> <base sha> <row> [<plan>] -> the row's tree event appended to the
# log of <plan>, else the bound run's; empty <tree> is the tree removed. rc 1 with nothing appended.
worktree_tree_event() {
  local root="${1:-}" tree="${4:-}" plan="${8:-}" rec
  [ -n "${7:-}" ] || return 1
  [ -n "$plan" ] || plan="$(_wt_workspace_plan "$root" "${2:-}")" || return 1
  [ "$plan" != none ] || return 1
  rec="$(_wt_proofs_path "$root" "$plan")" || return 1
  bionic_need log.sh log_append || return 1
  [ -n "$tree" ] || { RUN_LOG="$rec" log_append tree "row=$7" path= "branch=${5:-}" base= "by=${3:-}" why=removed; return; }
  RUN_LOG="$rec" log_append tree "row=$7" "path=$(_wt_tree_rel "$root" "$tree")" "branch=${5:-}" "base=${6:-}" "by=${3:-}"
}
_wt_tree_rel() {  # <root> <abs tree> -> the tree from the root, as a tree event names it
  local rp tree="${2:-}"
  rp="$(cd "${1:-}" 2>/dev/null && pwd -P)" || rp="${1:-}"
  case "$tree" in "$rp"/*) tree="${tree#"$rp"/}" ;; "$1"/*) tree="${tree#"$1"/}" ;; esac
  printf '%s' "$tree"
}
_wt_tree_record_plan() {  # <abs tree> -> the plan its own record names, read before the tree goes; nothing for none
  local l
  l="$(worktree_tree_record "${1:-}" 2>/dev/null)" || return 0
  l="$(line_field "$l" plan)"; [ "$l" = none ] || printf '%s' "$l"
}
# Each row whose latest tree event names the tree gets one with an empty path. rc 1 when one could not be written.
worktree_tree_gone() {  # <root> <sid> <abs tree> [<plan>]
  local root="${1:-}" plan="${4:-}" t rel row branch by rc=0
  [ -n "$plan" ] || plan="$(_wt_workspace_plan "$root" "${2:-}")" || return 1
  [ "$plan" != none ] || return 0
  bionic_need reader.sh reader_trees || return 1
  t="$(reader_trees "$plan")" || return 1
  rel="$(_wt_tree_rel "$root" "${3:-}")"
  while IFS=$'\t' read -r row branch by; do
    [ -n "$row" ] || continue
    worktree_tree_event "$root" "${2:-}" "$by" "" "$branch" "" "$row" "$plan" || rc=1
  done <<TREES
$(printf '%s\n' "$t" | awk -F'|' -v p="$rel" "$_READER_AWK"'{ q = line_kv("path"); sub(/\/$/, "", q) }
  q != "" && q == p { print line_kv("row") "\t" line_kv("branch") "\t" line_kv("by") }')
TREES
  return "$rc"
}

# <tree> -> its own record line; rc 1 when none.
worktree_tree_record() {  # <tree>
  local tree f line=""
  tree="$(_wt_abs "${1:-}")" || return 1
  f="$(_wt_tree_record_file "$tree")" && [ -f "$f" ] && [ ! -L "$f" ] || return 1
  IFS= read -r line < "$f" || [ -n "$line" ] || return 1
  line="${line%$'\r'}"
  case "$line" in "${TREE_RECORD_SCHEMA}|"*) : ;; *) return 1 ;; esac
  [ "$(line_field "$line" path)" = "$tree" ] || return 1
  printf '%s\n' "$line"
}

# The `worktree` cell of the Tasks row whose agent cell is <name>, in each <sid>'s bound plan in turn; rc 1 when none.
worktree_for_agent() {  # <root> <name> <sid>...
  local root="${1:-}" name="${2:-}" s plan rec
  shift 2
  bionic_need units.sh units_rows || return 1
  for s in "$@"; do
    [ -n "$s" ] || continue
    plan="$(_wt_workspace_plan "$root" "$s")" && [ "$plan" != none ] || continue
    rec="$(_wt_row_where "$plan" agent "$name")" || continue
    _wt_cell_tree "$root" "$(units_field "$rec" worktree)" && return 0
  done
  return 1
}

# 0 when no component of <path> is a symlink; per component, no subshell, on the permission hook's path.
_wt_unlinked_path() {  # <absolute path>
  local rest="${1#/}" at=""
  while [ -n "$rest" ]; do
    at="${at}/${rest%%/*}"
    [ -L "$at" ] && return 1
    case "$rest" in */*) rest="${rest#*/}" ;; *) rest="" ;; esac
  done
  return 0
}

# The candidates that count: every one (<all> 1) or the last. 0 printed, 1 none, 2 git cannot be asked.
_wt_listed_trees() {  # <root> <candidate paths, one per line> <all: 1 or 0>
  local listed main="" linked="" first=1 ref path p last="" nl=$'\n'
  listed="$(_wt_checkouts "$1")" || return 2
  while IFS=$'\t' read -r ref path; do
    if [ "$first" = 1 ]; then main="$path"; first=0; continue; fi
    linked="${linked}${path}${nl}"
  done <<< "$listed"
  while IFS= read -r p; do
    case "${nl}${linked}" in *"${nl}${p}${nl}"*) : ;; *) continue ;; esac
    case "${main}/" in "${p}"/*) continue ;; esac
    [ -d "$p" ] && [ -f "${p}/.git" ] || continue
    _wt_unlinked_path "$p" || continue
    if [ "$3" = 1 ]; then printf '%s\n' "$p"; fi
    last="$p"
  done <<< "$2"
  [ -n "$last" ] || return 1
  [ "$3" = 1 ] || printf '%s\n' "$last"
}

# A line is a candidate when it is this schema, names this session and carries an absolute path, CR dropped.
_wt_workspace_paths() {  # <root> <sid> <name> <all: 1 or 0>
  local f out
  f="$(_wt_workspaces_file "$1" "$2")" || return 2
  _wt_workspaces_unlinked "$1" "$f" || return 2
  [ -e "$f" ] || return 1
  { [ -f "$f" ] && [ -r "$f" ]; } || return 2
  out="$(WT_SID="$2" WT_NAME="$3" WT_ALL="$4" awk -F'|' -v schema="$WORKSPACE_SCHEMA" "$_LINE_FIELDS_AWK"'
    BEGIN { sid = ENVIRON["WT_SID"]; want = ENVIRON["WT_NAME"]; all = ENVIRON["WT_ALL"] }
    { sub(/\r$/, "") }
    $1 != schema { next }
    {
      p = line_kv("path")
      if (line_kv("session") != sid || substr(p, 1, 1) != "/") next
      if (all == "1" || line_kv("name") == want) print p
    }' "$f" 2>/dev/null)" || return 2
  [ -n "$out" ] || return 1
  _wt_listed_trees "$1" "$out" "$4"
}

workspace_for_name() {  # <root> <sid> <name> -> the last tree recorded for <name>; 1 none, 2 refused
  [ -n "${3:-}" ] || return 1
  _wt_workspace_paths "${1:-}" "${2:-}" "$3" 0
}

workspaces_of_session() {  # <root> <sid> -> every tree recorded, one per line; 1 none, 2 refused
  _wt_workspace_paths "${1:-}" "${2:-}" "" 1
}

