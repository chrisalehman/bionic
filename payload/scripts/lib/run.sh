# payload/scripts/lib/run.sh — one reader for "is there a run to protect", and for "which run answers for this
# session". Pure functions of disk, no writes; each states its contract where it is defined. A run stays active until
# closed or abandoned, never by a clock, because the thing walls check must be the thing that can arm them. Bash 3.2.
# Nothing runs at source time but the soft sources, which keep `. lib/run.sh` complete on its own.
#
# [WALL: tests/run-predicate.test.sh]

# The soft sources, guarded on the function, so a caller that already has one pays nothing.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need roots.sh docs_root
# time.sh is soft: a copy of this file read away from its directory finds none and still loads.
bionic_need time.sh _time_epoch || :
# plan-read.sh, the same way: the plan's header has one parser, and `plan_frontmatter_get` asks it.
bionic_need plan-read.sh plan_read_header
# normalize_newlines [file] -> the document with \r\n and a lone \r translated to \n, never deleted: every read here is
# line-anchored, and a CR-only plan collapsed to one line would read a live run as closed. No argument reads stdin.
normalize_newlines() {  # [file] -> LF-split text on stdout; no argument reads stdin
  awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }' "$@"
}

# _run_lines <file> -> the same read with an unreadable file kept silent: the readers walk paths that can vanish
# between the find and the read.
_run_lines() {
  normalize_newlines "$1" 2>/dev/null
}

# plan_frontmatter_get <plan> <key> -> that leading-frontmatter key's value, one quote layer stripped, trimmed; empty
# when absent; status 0 either way. Asks lib/plan-read.sh `plan_read_header` directly: a header needs no run.
plan_frontmatter_get() {
  local plan="$1" key="$2" v
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  [ -n "$key" ] || return 0
  v="$(plan_read_header "$plan" "$key")" && printf '%s\n' "${v#*=}"
  return 0
}

# plan_header_value <header> <key> -> the value of <key> and rc 0, or nothing and rc 1. <header> is the `key=value`
# lines `plan_read_header` printed, so a gate that asks many keys reads the plan once.
plan_header_value() {
  local v=$'\n'"$1"
  case "$v" in *$'\n'"$2="*) ;; *) return 1 ;; esac
  v="${v#*$'\n'"$2="}"; printf '%s\n' "${v%%$'\n'*}"
}

# plan_regression <plan> -> `no` when the frontmatter says exactly `regression: no`, `yes` for any other value, nothing
# when it declares none (the card prints `not declared`); exit 0. Only the explicit word relaxes anything.
plan_regression() {
  local v
  v="$(plan_frontmatter_get "${1:-}" regression)"
  case "$v" in
    '')  : ;;
    no)  printf 'no\n' ;;
    *)   printf 'yes\n' ;;
  esac
  return 0
}

# ---------- The budget, read one way ----------
#
# `parallel-budget: writers=N … source=…` in the plan's frontmatter, read only by these functions. The key is
# `parallel-budget:` at column 0, the spelling the governing-skill hook admits at Write; a field is whole
# (`max_writers=9` is none); a value is decimal digits as an integer (`08` is 8), else empty, which means unmeasured.

# budget_line_of <frontmatter text> -> the value after `parallel-budget:`, or empty. Text, since the governing-skill
# hook judges a Write's content before it lands.
budget_line_of() {  # <frontmatter text> -> the budget line's value, or empty
  awk '
    /^parallel-budget:/ { sub(/^parallel-budget:[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }
  ' <<< "${1:-}" 2>/dev/null
  return 0
}

# plan_budget_line <plan> -> the value in the plan's leading frontmatter block, or empty; a line in the body is prose.
plan_budget_line() {  # <plan> -> the budget line's value, or empty
  local plan="${1:-}" fm
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  fm=$(_run_lines "$plan" | awk '
        NR == 1 && $0 == "---" { f = 1; next }
        f && $0 == "---" { exit }
        f { print }')
  budget_line_of "$fm"
}

# budget_field <budget line> <key> -> that key's value, or empty; the first field wins. No process: it runs on the
# dispatch path and at every turn end.
budget_field() {  # <budget line> <key> -> a non-negative integer, or empty
  local s=" ${1:-} " key="${2:-}" v
  [ -n "$key" ] || return 0
  s="${s//$'\t'/ }"
  case "$s" in
    *" ${key}="*) v="${s#* "${key}"=}"; v="${v%% *}" ;;
    *) return 0 ;;
  esac
  case "$v" in ''|*[!0-9]*) return 0 ;; esac
  [ "${#v}" -le 9 ] || return 0
  printf '%s' "$((10#$v))"
  return 0
}

# budget_cap <plan> -> `writers=<n>` when the line's first `source=` is `user` or `override`, a person's word, else
# nothing: a probe's number caps nothing, since the gate reads the machine as it is.
budget_cap() {  # <plan> -> `writers=<n>`, or nothing
  local line w s
  line="$(plan_budget_line "${1:-}")"
  [ -n "$line" ] || return 0
  w="$(budget_field "$line" writers)"
  [ -n "$w" ] || return 0
  s=" ${line//$'\t'/ } "
  case "$s" in *" source="*) s="${s#* source=}"; s="${s%% *}" ;; *) return 0 ;; esac
  case "$s" in user|override) printf 'writers=%s' "$w" ;; esac
  return 0
}

# _run_candidates <droot> -> every plan page at 15 (`_run_page15`) under <droot>/plans then <droot>/incidents, to depth
# 2, NUL-separated, in `find`'s order; nothing and exit 0 when none. Depth 2 is the layout's `plans/<epic>/<wave>`.
# An unreadable candidate or folder prints `bound-unreadable <path>` on stderr and is skipped, never read as closed.
_run_candidates() {
  local droot="$1"
  local f d
  for d in "$droot/plans" "$droot/incidents"; do
    [ -d "$d" ] || continue
    if [ ! -r "$d" ] || [ ! -x "$d" ]; then
      printf 'bound-unreadable %s\n' "$d" >&2
      continue
    fi
    # Each depth-1 folder is asked whether it opens, by glob, not a second `find` fork: a plan under one that does
    # not is invisible to the walk. Dot-folders too, since `find` descends them; links not, since it does not.
    for f in "$d"/*/ "$d"/.[!.]*/; do
      f="${f%/}"
      [ -d "$f" ] && [ ! -L "$f" ] || continue
      [ -r "$f" ] && [ -x "$f" ] || printf 'bound-unreadable %s\n' "$f" >&2
    done
    while IFS= read -r -d '' f; do
      if plan_unreadable "$f" >/dev/null; then
        printf 'bound-unreadable %s\n' "$f" >&2
        continue
      fi
      _run_page15 "$d" "$droot" "$f" || continue
      printf '%s\0' "$f"
    done < <(find "$d" -maxdepth 2 -type f -name '*.md' -print0 2>/dev/null)
  done
}

# _run_page15 <walked dir> <droot> <file> -> 0 when the file is a `*.plan.md` under <droot>/plans or <droot>/incidents
# whose header says `canonical_sdlc_version: 15`; its run's state is its log. A plain `plan.md`, whose record
# (lib/reader.sh `reader_record`) every incident would share, is none.
_run_page15() {
  case "$1" in "$2/plans"|"$2/incidents") ;; *) return 1 ;; esac
  case "$3" in *.plan.md) [ "$(plan_read_header "$3" canonical_sdlc_version)" = canonical_sdlc_version=15 ] ;; *) return 1 ;; esac
}

# active_plan <root> -> the newest candidate of `_run_candidates` by mtime; exit 1 and nothing when none qualifies.
active_plan() {
  local root="$1"
  local droot
  droot=$(docs_root "$root")
  local plan="" f
  while IFS= read -r -d '' f; do
    # The shell's `-nt`: whole seconds under bash 3.2, a tie keeping walk order. `open_runs` orders with the same
    # comparator, so its line 1 is this answer.
    if [ -z "$plan" ] || [ "$f" -nt "$plan" ]; then
      plan="$f"
    fi
  done < <(_run_candidates "$droot")
  [ -n "$plan" ] || return 1
  printf '%s\n' "$plan"
}

# plan_unreadable <path> -> exit 0 iff the path names a plan that is there and cannot be read, printing the component
# that cannot be opened; exit 1, silent, otherwise. Two shapes, and `-e`/`-f`/`-r` see only the first:
#   - the path exists and is not a readable regular file (mode 000, a directory, …) -> itself
#   - the path does not exist as far as this process can tell, and its nearest existing ancestor is a folder that
#     cannot be searched -> that folder: a plan in a mode-000 folder answers `-e` false as a deleted plan does.
# A plan absent under folders that open is exit 1: gone, not unreadable; so is a link whose target is gone.
plan_unreadable() {
  local p="${1:-}" d
  [ -n "$p" ] || return 1
  if [ -e "$p" ]; then
    [ -f "$p" ] && [ -r "$p" ] && return 1
    printf '%s\n' "$p"
    return 0
  fi
  d="$p"
  while :; do
    case "$d" in
      */*) d="${d%/*}"; [ -n "$d" ] || d="/" ;;
      *)   d="." ;;
    esac
    if [ -e "$d" ]; then
      [ -d "$d" ] && [ ! -x "$d" ] || return 1
      printf '%s\n' "$d"
      return 0
    fi
    case "$d" in /|.) return 1 ;; esac
  done
}

# plan_parked_why <plan> -> the reason the plan is parked, rc 0: the first non-blank body line of a flush-left
# `## Wake Note`, else its heading's title; rc 1, nothing printed, when the plan is not parked. Fenced text is
# skipped, and the template's `(none)` parks nothing. A `|` is folded to `/` so it fits a table cell. close-out.sh
# closes a parked plan without the merge act.
plan_parked_why() {
  [ -f "${1:-}" ] || return 1
  local r h b
  h="$(plan_read_heading "$1" "Wake Note")" || return 1
  b="$(plan_read_section "$1" Wake | awk '!d && NF { d = 1; sub(/^[ \t]*(- )?/, ""); print (tolower($0) ~ /^\(?none\)?\.?$/ ? "n" : "w" $0) }')"
  case "$b" in
    w*) r="${b#w}" ;;
    n) r="" ;;
    *) r="$(printf '%s\n' "$h" | awk -F'\t' 'NR == 1 { t = $3; sub(/^[ \t—:-]*/, "", t); print t }')" ;;
  esac
  r="${r%"${r##*[![:space:]]}"}"; r="${r//|//}"
  [ -n "$r" ] || return 1
  printf '%s\n' "$r"
}

# run_open <plan-path> -> exit 0 iff that one file reads as an open run, silent; 1 closed or gone (a binding outlives
# its file); 3 a plan there and unreadable, or a place that cannot be read, since closed would stop protecting a run
# mid-flight. The state is the reader's (lib/proof.sh `proof_step_held`): a sub-step letter is stripped, 0 to 8 are
# open, 9 is open until delivered, any other value is no step.
run_open() {
  local plan="$1" place n step
  [ -n "$plan" ] || return 1
  plan_unreadable "$plan" >/dev/null && return 3
  [ -f "$plan" ] || return 1
  _run_place "$plan" >/dev/null || return 3
  place="$_PROOF_PLACE"
  case "$place" in *state=open*) : ;; *) return 1 ;; esac
  n=""; case "$place" in n=*) n="${place%%$'\n'*}"; n="${n#n=}" ;; esac
  step="${n%[ab]}"
  case "$step" in ''|*[!0-9]*) return 1 ;; esac
  [ "$((10#$step))" -le 9 ]
}

# run_open_member <root> <canonical plan path> -> 0 iff `open_runs <root>` would list the plan, asked of it alone: a
# `*.plan.md` at depth 1 or 2 under plans/ or incidents/ that `_run_page15` and `run_open` admit. The folder is compared
# with the tree's `pwd -P`, as `find` reaches it, so a plan under a symlinked folder is no member.
run_open_member() {
  local root="$1" want="$2" droot sub proot d rest base
  base="${want##*/}"
  case "$base" in *.plan.md) ;; *) return 1 ;; esac
  droot=$(docs_root "$root") || return 1
  d="${want%/*}"
  for sub in plans incidents; do
    proot=$(cd "$droot/$sub" 2>/dev/null && pwd -P) || continue
    if [ "$d" = "$proot" ]; then
      :
    else
      case "$d" in "$proot"/*) rest="${d#"$proot"/}"; case "$rest" in */*) continue ;; esac ;; *) continue ;; esac
    fi
    _run_page15 "$droot/$sub" "$droot" "$want" || return 1
    run_open "$want"
    return
  done
  return 1
}

# _run_place <plan> -> the reader's held answer of where the run stands (`n=`, `state=`, `approved=`), also left in
# _PROOF_PLACE; 2 when it cannot be read. lib/proof.sh, beside this file, is loaded the first time.
_run_place() {
  bionic_need proof.sh proof_step_held || return 2
  proof_step_held "$1"
}

_run_reader() { bionic_need reader.sh reader_main; }  # -> 0 once lib/reader.sh, beside this file, is loaded in this shell

# run_step <plan> -> the reader's `step` answer: `n=<step>` when one stands, then `state=open|delivered|abandoned`.
run_step() {
  _run_reader || return 1
  reader_main "${1:-}" step
}

# active_run <root> -> exit 0 + the plan path iff active_plan succeeds and run_open holds on it; else exit 1, silent.
active_run() {
  local root="$1"
  local plan
  plan=$(active_plan "$root") || return 1
  run_open "$plan" || return 1
  printf '%s\n' "$plan"
}

# open_runs <root> -> every candidate run_open holds on, one path per line, newest mtime first, ties in discovery
# order; exit 1 and silent when none. Line 1 is active_run's answer whenever active_run has one.
open_runs() {
  local root="$1"
  local droot
  droot=$(docs_root "$root")
  local f i j lo hi mid
  local cnt=0
  local -a ord
  while IFS= read -r -d '' f; do
    run_open "$f" || continue
    # Binary insertion with `active_plan`'s `-nt`: false for a prefix of the newest-first `ord`, true for the rest.
    # Element-wise reads only: `"${ord[@]}"` of an empty array is unbound under bash 3.2 `set -u`.
    lo=0; hi="$cnt"
    while [ "$lo" -lt "$hi" ]; do
      mid=$(( (lo + hi) / 2 ))
      if [ "$f" -nt "${ord[$mid]}" ]; then hi="$mid"; else lo=$((mid + 1)); fi
    done
    j="$cnt"
    while [ "$j" -gt "$lo" ]; do
      ord[$j]="${ord[$((j - 1))]}"
      j=$((j - 1))
    done
    ord[$lo]="$f"
    cnt=$((cnt + 1))
  done < <(_run_candidates "$droot")
  [ "$cnt" -gt 0 ] || return 1

  # Not `stat` and `sort`: a key finer or coarser than the shell's `-nt` would disagree with active_plan.
  i=0
  while [ "$i" -lt "$cnt" ]; do
    printf '%s\n' "${ord[$i]}"
    i=$((i + 1))
  done
  return 0
}

# live_runs <root> [<open set>] -> the subset of open_runs (or of the set handed in) whose mtime is within the
# `live-window:` config value of now (`BIONIC_NOW_EPOCH` overrides it), in order; exit 1 and nothing when empty. A
# filter, never a second walk, so it cannot loosen a gate that measures against the open rule. The window is
# `Nd|Nh|Nm|Ns`; an unparseable one falls back to the default, since zero empties the set and unbounded means open.
live_runs() {
  local root="$1"
  local open_set raw try n u mult secs="" now cutoff f mt cnt=0
  local window_default="7d"

  if [ "$#" -ge 2 ]; then open_set="$2"; else open_set=$(open_runs "$root") || return 1; fi
  [ -n "$open_set" ] || return 1

  raw=$(config_value "$root" "live-window" "$window_default")
  for try in "$raw" "$window_default"; do
    n="${try%[dhms]}"
    u="${try#"$n"}"
    case "$n" in ''|*[!0-9]*) continue ;; esac
    case "$u" in
      d) mult=86400 ;;
      h) mult=3600 ;;
      m) mult=60 ;;
      s) mult=1 ;;
      *) continue ;;
    esac
    # Base 10 explicitly: bash reads a leading zero as octal.
    secs=$(( 10#$n * mult ))
    break
  done
  [ -n "$secs" ] || return 1

  now="$(time_now)"
  cutoff=$(( now - secs ))

  # A path that cannot be stat'ed is not live: admitting it would bind a session to a file nothing can read.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    mt=$(file_mtime "$f") || mt=""
    case "$mt" in ''|*[!0-9]*) continue ;; esac
    [ "$mt" -ge "$cutoff" ] || continue
    printf '%s\n' "$f"
    cnt=$((cnt + 1))
    # A here-string: a here-doc would expand `$` and backticks in a path, and a pipe would lose `cnt` in a subshell.
  done <<<"$open_set"

  [ "$cnt" -gt 0 ] || return 1
  return 0
}

# ---------- Engagement: the single switch every bionic hook reads first ----------
#
# `hooks/engage.sh` writes the marker when the canonical-sdlc skill is invoked; every hook asks `engaged_session`
# first and exits silently when it is false. The marker is never removed during the session. lib/binding.sh is its
# one writer. Its presence opens walls, so every unreadable state (absent, a link, a foreign or empty sid, `unknown`)
# reads as not engaged: the arming partition is the consent boundary.

# engaged_marker_path <root> <sid> -> the marker path, or exit 1 on a sid that is empty,
# `unknown`, or carries any character outside [A-Za-z0-9_-] (the stamp's own shape rule).
engaged_marker_path() {
  local root="$1" sid="$2"
  [ -n "$root" ] && [ -n "$sid" ] || return 1
  [ "$sid" = "unknown" ] && return 1
  case "$sid" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/engaged-%s.state\n' "$root" "$sid"
}

# engaged_session <root> <sid> -> exit 0 iff a REGULAR file exists at the marker path. A
# symlink there is refused before it is followed, matching the stamp guard. Silent both ways.
engaged_session() {
  local f
  f=$(engaged_marker_path "$1" "$2") || return 1
  [ -L "$f" ] && return 1
  [ -f "$f" ]
}

# ---------- THE SESSION'S OWN RUN ----------

# session_binding <root> <sid> -> the plan the session's binding record names, or `none`, exit 0; exit 1 and silent
# when no record stands. The record lives in the seal's home (lib/seal.sh), loaded the first time.
session_binding() {
  engaged_marker_path "$1" "$2" >/dev/null || return 1
  _run_seal && seal_binding_warm "$1" || return 1
  seal_binding_get "$1" "$2"
}

_run_seal() { bionic_need seal.sh seal_binding_get; }  # -> 0 once lib/seal.sh, beside this file, is loaded in this shell

# session_plan <root> <sid> -> the session's bound plan, exit 0; exit 1 and silent when there is no binding. The record
# beside the seal answers when it stands, `none` included, since the marker sits where a tool can rewrite it; else the
# marker does. Absent, empty, no `plan=` line and `plan=none` are no binding.
session_plan() {
  local root="$1" sid="$2"
  local f rec
  f=$(engaged_marker_path "$root" "$sid") || return 1
  # The home is resolved here, in this shell, so the substitution below inherits it.
  if _run_seal && seal_binding_warm "$root" && rec=$(seal_binding_get "$root" "$sid"); then
    [ "$rec" != none ] || return 1
    printf '%s\n' "$rec"
    return 0
  fi
  [ -L "$f" ] && return 1
  [ -f "$f" ] || return 1
  local lines val
  lines=$(_run_lines "$f")
  val=$(grep -m1 -E '^plan=' <<< "$lines" | sed -E 's/^plan=//')
  case "$val" in
    ''|none) return 1 ;;
  esac
  printf '%s\n' "$val"
}

# session_run <root> <sid> -> one line naming the verdict, and an exit status per verdict:
#
#   bound-open <path>        0   the session's own plan, and it is open
#   bound-closed <path>      2   the session's own plan: delivered, abandoned, or gone
#   bound-unreadable <path>  3   the session's own plan is there and cannot be read
#   fallback <path>          0   no binding; the root's newest open run, announced and never acted on
#   none                     1   no binding and no open run in the root
#
# A bound session never yields `fallback`: the moment its run closes is the moment a scan would hand it somebody
# else's. Every consumer of `fallback` prints `run_unbound_advisory` and takes its `none` path.
session_run() {
  local root="$1" sid="$2"
  local plan
  if plan=$(session_plan "$root" "$sid"); then
    local st=0
    run_open "$plan" || st=$?
    if [ "$st" -eq 0 ]; then
      printf 'bound-open %s\n' "$plan"
      return 0
    fi
    if [ "$st" -eq 3 ] || plan_unreadable "$plan" >/dev/null; then
      printf 'bound-unreadable %s\n' "$plan"
      return 3
    fi
    printf 'bound-closed %s\n' "$plan"
    return 2
  fi
  if plan=$(active_run "$root"); then
    printf 'fallback %s\n' "$plan"
    return 0
  fi
  printf 'none\n'
  return 1
}

# run_unbound_advisory <plan> -> the one sentence an unbound session is told (tests/cross-gate-agreement.test.sh holds
# its consumers to it). The poker's name goes in as an argument, so the name scan (lib/anchors.sh) reads no run of it.
run_unbound_advisory() {  # <plan>
  printf "run resolved by newest-plan fallback (session unbound) — %s; bind with %s.sh bind %s, or write this session's plan\n" \
    "${1:-}" session-poker "${1:-}"
}

# session_working_branch <root> <sid> -> the bound plan's `working-branch:` on stdout, exit 0, open or closed; otherwise
# one refusal line on stdout and a status:
#
#   no-bound-plan state=none                 1   no binding, and the root has no open run
#   no-bound-plan state=fallback plan=<p>    1   no binding; the root's newest run is never this session's target
#   bound-unreadable plan=<p>                3   the bound plan is there and cannot be read
#   no-working-branch plan=<p>               4   the bound plan is gone, or names no branch
session_working_branch() {
  local root="$1" sid="$2" verdict plan wb
  verdict=$(session_run "$root" "$sid") || :
  plan="${verdict#* }"
  case "$verdict" in
    bound-open\ *|bound-closed\ *) : ;;
    bound-unreadable\ *) printf 'bound-unreadable plan=%s\n' "$plan"; return 3 ;;
    fallback\ *) printf 'no-bound-plan state=fallback plan=%s\n' "$plan"; return 1 ;;
    *) printf 'no-bound-plan state=none\n'; return 1 ;;
  esac
  wb=$(plan_working_branch "$plan")
  if [ -z "$wb" ]; then
    run_no_branch_why "$plan"; printf '\n'
    return 4
  fi
  printf '%s\n' "$wb"
}

# run_no_branch_why <plan> -> the no-working-branch reason, no newline, as the landing prints it too
run_no_branch_why() { printf 'no-working-branch plan=%s' "$1"; }

# plan_working_branch <plan> -> the `working-branch:` key's first word, quotes off, or nothing: its one reader.
plan_working_branch() {  # <plan>
  local plan="${1:-}" wb
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  wb="$(plan_read_header "$plan" working-branch)" && wb="${wb#*=}"
  wb="${wb%%[[:space:]]*}"
  case "$wb" in [\'\"]*) wb="${wb#?}" ;; esac
  case "$wb" in *[\'\"]) wb="${wb%?}" ;; esac
  printf '%s' "$wb"
}

# ─── The review rigor level ──────────────
#
# rigor_level <word> -> `single` or `double`; nothing and rc 1 for any other word, the empty one included.
# rigor_print <word> -> `review rigor: <level> (<one|two> independent mind[s])`; rc 1 where rigor_level refuses.
# A level is the count of independent minds: `single`, the critic holds every question; `double`, the auditor takes
# `evidence` (lib/proof.sh PROOF_DEALING). Every site that tests the word calls it.
rigor_level() {
  case "${1:-}" in
    single) echo single ;;
    double) echo double ;;
    *)      return 1 ;;
  esac
}

rigor_print() {
  case "$(rigor_level "${1:-}")" in
    single) echo "review rigor: single (one independent mind)" ;;
    double) echo "review rigor: double (two independent minds)" ;;
    *)      return 1 ;;
  esac
}

# ─── What review may do unasked ─────────────────────
#
# Three header fields the user owns, written by Step 0 beside `rigor:`, with their per-level defaults:
#
#   review-cadence:  once                                       both levels
#   fix-policy:      a comma-joined set over FIX_POLICY_VOCAB    S1,S2-on at both levels
#   fix-cap:         a whole number, or <n>% of the ## Tasks rows  2 at single, 10% at double
#
# A plan with none of the three reads the defaults. A field is read verbatim: `S1` names both reaches, `S1-on` one.
#
# review_cadence_level <word>  -> `once`; nothing and rc 1 for any other word.
# fix_policy_bad <set>         -> nothing, rc 0, when every comma-joined word is in the vocabulary and there is one;
#                                 else rc 1, printing the first word outside it (empty for an empty word or set).
# fix_policy_covers <set> <S<n>> <on|off> -> rc 0 when the set names the severity whole or at that reach.
# fix_cap_default <level>      -> `2` at single, `10%` at double; rc 1 for no level.
# fix_cap_render <field> <level> <rows> -> the field's number, or its percent of <rows> rounded up, or the level's
#                                 default; nothing and rc 1 for a field that is no count, or no field and no level.
REVIEW_CADENCE_DEFAULT="once"
FIX_POLICY_VOCAB="S1 S1-on S1-off S2 S2-on S2-off S3 S4"
FIX_POLICY_DEFAULT="S1,S2-on"

review_cadence_level() {
  case "${1:-}" in
    once) echo once ;;
    *)    return 1 ;;
  esac
}

fix_policy_bad() {
  local set="${1:-}" w rest
  case "$set" in *[![:space:]]*) : ;; *) echo ""; return 1 ;; esac
  rest="$set,"
  while [ -n "$rest" ]; do
    w="${rest%%,*}"; rest="${rest#*,}"
    w="${w#"${w%%[![:space:]]*}"}"; w="${w%"${w##*[![:space:]]}"}"
    case " $FIX_POLICY_VOCAB " in
      *" $w "*) [ -n "$w" ] && continue ;;
    esac
    printf '%s\n' "$w"; return 1
  done
  return 0
}

fix_policy_covers() {
  local set="${1:-}" sev="${2:-}" reach="${3:-}" w rest
  fix_policy_bad "$set" >/dev/null || return 1
  rest="$set,"
  while [ -n "$rest" ]; do
    w="${rest%%,*}"; rest="${rest#*,}"
    w="${w#"${w%%[![:space:]]*}"}"; w="${w%"${w##*[![:space:]]}"}"
    [ "$w" = "$sev" ] || [ "$w" = "$sev-$reach" ] && return 0
  done
  return 1
}

fix_cap_default() {
  case "$(rigor_level "${1:-}")" in
    single) echo 2 ;;
    double) echo 10% ;;
    *)      return 1 ;;
  esac
}

fix_cap_render() {
  local field="${1:-}" level="${2:-}" rows="${3:-0}" n
  [ -n "$field" ] || field="$(fix_cap_default "$level")" || return 1
  case "$rows" in ''|*[!0-9]*) rows=0 ;; esac
  case "$field" in
    *[!0-9%]*|''|%*|*%?*) return 1 ;;
    *%) n="${field%\%}"; echo $(( (10#$n * 10#$rows + 99) / 100 )) ;;
    *)  echo $(( 10#$field )) ;;
  esac
}
