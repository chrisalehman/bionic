# payload/scripts/lib/run.sh — is there a run to protect, and which run answers for this session. Reads only. A run
# stays active until closed or abandoned, never by a clock: what a wall checks must be what can arm it. Bash 3.2.
#
# [WALL: tests/run-predicate.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need roots.sh docs_root
bionic_need time.sh _time_epoch || :
bionic_need plan-read.sh plan_read_header
# normalize_newlines [file|stdin] -> the text with \r\n and a lone \r made \n: a CR-only plan read as one line reads closed.
normalize_newlines() {
  awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }' "$@"
}

# _run_lines <file> -> normalize_newlines, silent on a file gone since the walk found it.
_run_lines() {
  normalize_newlines "$1" 2>/dev/null
}

# plan_frontmatter_get <plan> <key> -> the header key's value (plan_read_header), or empty; rc 0.
plan_frontmatter_get() {
  local plan="$1" key="$2" v
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  [ -n "$key" ] || return 0
  v="$(plan_read_header "$plan" "$key")" && printf '%s\n' "${v#*=}"
  return 0
}

# plan_header_value <header> <key> -> <key>'s value in plan_read_header's `key=value` lines, rc 0; rc 1 when absent.
plan_header_value() {
  local v=$'\n'"$1"
  case "$v" in *$'\n'"$2="*) ;; *) return 1 ;; esac
  v="${v#*$'\n'"$2="}"; printf '%s\n' "${v%%$'\n'*}"
}

PLAN_REGRESSION_WORDS="yes no end"
# Ends `yes`'s wait for a quiet queue; high: a backstop.
PLAN_REGRESSION_BACKSTOP=10

# plan_regression_at <plan> -> `no` or `end` exactly, else `yes` (no line too); nothing with no plan.
plan_regression_at() {
  local v
  [ -f "${1:-}" ] || return 0
  v="$(plan_frontmatter_get "$1" regression)"
  case "$v" in
    no|end) printf '%s\n' "$v" ;;
    *)      printf 'yes\n' ;;
  esac
  return 0
}

# plan_override_words <setting> -> the values an override of <setting> takes; 1 for a setting no override writes.
plan_override_words() {
  case "${1:-}" in
    regression) printf '%s\n' "$PLAN_REGRESSION_WORDS" ;;
    rigor) printf 'double single\n' ;;
    design-interview) printf 'true false\n' ;;
    design) printf 'required waived\n' ;;
    *) return 1 ;;
  esac
}

# plan_regression_declared <plan> -> 0 when the plan states regression:.
plan_regression_declared() { [ -n "$(plan_frontmatter_get "${1:-}" regression)" ]; }

# plan_regression_clause <setting> <root> -> when the whole run runs.
plan_regression_clause() {
  local w
  bionic_need follow.sh follow_run_words || { printf '%s\n' "$(bionic_unread "when the whole run runs")"; return 0; }
  w="$(follow_run_words "${2:-}")"
  case "${1:-}" in
    no)  printf 'no %s runs\n' "$w" ;;
    end) printf 'the %s runs once the last build task has merged\n' "$w" ;;
    *)   printf 'adaptive batching: the %s runs when the queue is quiet, or once %s versions wait\n' "$w" "$PLAN_REGRESSION_BACKSTOP" ;;
  esac
}

# plan_regression <plan> -> plan_regression_at with `end` read `yes`.
plan_regression() {
  local v
  v="$(plan_regression_at "${1:-}")"
  case "$v" in '') : ;; end) printf 'yes\n' ;; *) printf '%s\n' "$v" ;; esac
  return 0
}

# `parallel-budget: writers=N … source=…` at column 0 of the frontmatter: a field is whole (`max_writers=9` is none),
# a value decimal digits (`08` is 8), else empty, unmeasured.
# budget_line_of <frontmatter text> -> the value after `parallel-budget:`, or empty.
budget_line_of() {
  awk '
    /^parallel-budget:/ { sub(/^parallel-budget:[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }
  ' <<< "${1:-}" 2>/dev/null
  return 0
}

# plan_budget_line <plan> -> budget_line_of the leading frontmatter; a line in the body is prose.
plan_budget_line() {
  local plan="${1:-}" fm
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  fm=$(_run_lines "$plan" | awk '
        NR == 1 && $0 == "---" { f = 1; next }
        f && $0 == "---" { exit }
        f { print }')
  budget_line_of "$fm"
}

# budget_field <budget line> <key> -> the first field's integer, or empty. No fork: it runs on the dispatch path.
budget_field() {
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

# budget_cap <plan> -> `writers=<n>` when the first `source=` is `user` or `override`, else nothing: a probe caps none.
budget_cap() {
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

# _run_candidates <droot> -> each plan page (`_run_page15`) under plans/ then incidents/, depth 2, NUL-separated. An
# unreadable one prints `bound-unreadable <path>` on stderr and is skipped, never read as closed.
_run_candidates() {
  local droot="$1"
  local f d
  for d in "$droot/plans" "$droot/incidents"; do
    [ -d "$d" ] || continue
    if [ ! -r "$d" ] || [ ! -x "$d" ]; then
      printf 'bound-unreadable %s\n' "$d" >&2
      continue
    fi
    # find cannot see into a folder that does not open, so each depth-1 folder is asked.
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

# _run_page15 <walked dir> <droot> <file> -> 0 for a `*.plan.md` there whose header says `canonical_sdlc_version: 15`.
_run_page15() {
  case "$1" in "$2/plans"|"$2/incidents") ;; *) return 1 ;; esac
  case "$3" in *.plan.md) [ "$(plan_read_header "$3" canonical_sdlc_version)" = canonical_sdlc_version=15 ] ;; *) return 1 ;; esac
}

# active_plan <root> -> the newest candidate by `-nt`; rc 1, silent, when none.
active_plan() {
  local root="$1"
  local droot
  droot=$(docs_root "$root")
  local plan="" f
  while IFS= read -r -d '' f; do
    # Ties keep walk order; open_runs sorts by the same `-nt`, so its line 1 is this answer.
    if [ -z "$plan" ] || [ "$f" -nt "$plan" ]; then
      plan="$f"
    fi
  done < <(_run_candidates "$droot")
  [ -n "$plan" ] || return 1
  printf '%s\n' "$plan"
}

# plan_unreadable <path> -> rc 0 and the component that cannot be opened when the plan is there and unreadable, or
# absent under a folder that cannot be searched; rc 1, silent, when readable or gone.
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

# plan_parked_why <plan> -> the first body line of a flush-left `## Wake Note` (`|` made `/`), else its heading's
# title; rc 1, silent, when not parked or `(none)`.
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

# run_open <plan> -> silent; 0 open (state open, step 0-9, a sub-step letter off), 1 closed or gone, 3 unreadable, never
# closed: that would drop a live run's walls. Keys file or fold, it leaves KEYS_STEP and KEYS_STATE, empty when unread.
run_open() {
  local plan="$1" step
  KEYS_STEP="" KEYS_STATE=""
  [ -n "$plan" ] || return 1
  plan_unreadable "$plan" >/dev/null && return 3
  [ -f "$plan" ] || return 1
  _run_keys "$plan" || { KEYS_STEP="" KEYS_STATE=""; return 3; }
  [ "$KEYS_STATE" = open ] || return 1
  step="${KEYS_STEP%[ab]}"
  case "$step" in ''|*[!0-9]*) return 1 ;; esac
  [ "$((10#$step))" -le 9 ]
}

# _run_keys <plan> -> KEYS_STEP, KEYS_STATE: the file's, else the fold's, the file mended.
_run_keys() {
  local log _PROOF_PLACE _PROOF_PLACE_ORDER _PROOF_PLACE_SESSIONS
  bionic_need keys.sh keys_read || return 1
  if bionic_need reader.sh reader_log && log="$(reader_log "$1" 2>/dev/null)" && keys_at "$log"; then
    keys_read "$_KEYS_FILE" && return 0
  else
    _KEYS_FILE=""
  fi
  _run_place "$1" >/dev/null && keys_split "$_PROOF_PLACE" || return 1
  keys_mend "$KEYS_STEP" "$KEYS_STATE"
  keys_split "$_PROOF_PLACE"
}

# run_open_member <root> <canonical plan> -> 0 iff `open_runs <root>` would list it; a symlinked folder holds none.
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

# _run_place <plan> -> proof_step_held's answer, also in _PROOF_PLACE; 2 when lib/proof.sh cannot load.
_run_place() {
  bionic_need proof.sh proof_step_held || return 2
  proof_step_held "$1"
}

_run_reader() { bionic_need reader.sh reader_main; }

# run_step <plan> -> lib/reader.sh's `step` answer: `n=<step>`, then `state=open|delivered|abandoned`.
run_step() {
  _run_reader || return 1
  reader_main "${1:-}" step
}

# active_run <root> -> the active_plan path when run_open holds on it; rc 1, silent, otherwise.
active_run() {
  local root="$1"
  local plan
  plan=$(active_plan "$root") || return 1
  run_open "$plan" || return 1
  printf '%s\n' "$plan"
}

# open_runs <root> -> each open candidate, newest `-nt` first; rc 1, silent, when none.
open_runs() {
  local root="$1"
  local droot
  droot=$(docs_root "$root")
  local f i j lo hi mid
  local cnt=0
  local -a ord
  while IFS= read -r -d '' f; do
    run_open "$f" || continue
    # Binary insertion. Element reads only: an empty array's [@] is unbound under bash 3.2 set -u.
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

  # Not stat and sort: another key would disagree with active_plan.
  i=0
  while [ "$i" -lt "$cnt" ]; do
    printf '%s\n' "${ord[$i]}"
    i=$((i + 1))
  done
  return 0
}

# live_runs <root> [<open set>] -> those of the set (default open_runs) modified within the last seven days
# (`BIONIC_NOW_EPOCH` for now); rc 1 when none. A filter, never a second walk.
live_runs() {
  local root="$1"
  local open_set now cutoff f mt cnt=0

  if [ "$#" -ge 2 ]; then open_set="$2"; else open_set=$(open_runs "$root") || return 1; fi
  [ -n "$open_set" ] || return 1

  now="$(time_now)"
  cutoff=$(( now - 604800 ))

  # A path that cannot be stat'ed is not live.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    mt=$(file_mtime "$f") || mt=""
    case "$mt" in ''|*[!0-9]*) continue ;; esac
    [ "$mt" -ge "$cutoff" ] || continue
    printf '%s\n' "$f"
    cnt=$((cnt + 1))
    # A here-string: a pipe would lose cnt in a subshell, a here-doc expand a path.
  done <<<"$open_set"

  [ "$cnt" -gt 0 ] || return 1
  return 0
}

# ---------- Engagement ----------
# Every hook asks engaged_session first. The marker opens walls, so every unreadable state reads not engaged.

# engaged_marker_path <root> <sid> -> the marker path; rc 1 for a sid empty, `unknown`, or outside [A-Za-z0-9_-].
engaged_marker_path() {
  local root="$1" sid="$2"
  [ -n "$root" ] && [ -n "$sid" ] || return 1
  [ "$sid" = "unknown" ] && return 1
  case "$sid" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/engaged-%s.state\n' "$root" "$sid"
}

# engaged_session <root> <sid> -> 0 iff a regular file, not a link, is at the marker path; silent.
engaged_session() {
  local f
  f=$(engaged_marker_path "$1" "$2") || return 1
  [ -L "$f" ] && return 1
  [ -f "$f" ]
}

close_account() {
  local sid
  sid="$(printf '%s' "${1:-}" | LC_ALL=C tr -cd 'A-Za-z0-9_-' | cut -c1-8)"
  printf '.bionic/tmp/close-%s.out' "${sid:-session}"
}

# session_binding <root> <sid> -> the plan the binding record names, or `none`; rc 1, silent, when none stands.
session_binding() {
  engaged_marker_path "$1" "$2" >/dev/null || return 1
  _run_seal && seal_binding_warm "$1" || return 1
  seal_binding_get "$1" "$2"
}

_run_seal() { bionic_need seal.sh seal_binding_get; }

# session_plan <root> <sid> -> the bound plan; rc 1, silent, when none. The record beside the seal answers first, since
# a tool can rewrite the marker; else the marker's `plan=`.
session_plan() {
  local root="$1" sid="$2"
  local f rec
  f=$(engaged_marker_path "$root" "$sid") || return 1
  # Warm in this shell, so the substitution below inherits the home.
  if _run_seal && seal_binding_warm "$root" && rec=$(seal_binding_get "$root" "$sid"); then
    [ "$rec" != none ] || return 1
    printf '%s\n' "$rec"
    return 0
  fi
  [ -L "$f" ] && return 1
  [ -f "$f" ] || return 1
  local val="" nl=$'\n' cr=$'\r'
  { IFS= read -r -d '' val < "$f"; } 2>/dev/null
  val="${val//$cr$nl/$nl}"; val="$nl${val//$cr/$nl}"
  case "$val" in *"${nl}plan="*) val="${val#*"${nl}plan="}"; val="${val%%"$nl"*}" ;; *) val="" ;; esac
  case "$val" in
    ''|none) return 1 ;;
  esac
  printf '%s\n' "$val"
}

# session_run <root> <sid> -> one verdict line and its status:
#   bound-open <path>        0   bound-closed <path>  2 (delivered, abandoned or gone)   bound-unreadable <path>  3
#   fallback <path>          0   no binding; the newest open run, announced and never acted on
#   none                     1
# A bound session never yields `fallback`, or a closed run would hand it another's.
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

# run_unbound_advisory <plan> -> the one sentence an unbound session is told. The poker's name is an argument so the
# name scan (lib/anchors.sh) reads no run of it.
run_unbound_advisory() {
  printf "run resolved by newest-plan fallback (session unbound) — %s; bind with %s.sh bind %s, or write this session's plan\n" \
    "${1:-}" session-poker "${1:-}"
}

# session_working_branch <root> <sid> -> the bound plan's `working-branch:`, rc 0; else one line and a status:
#   no-bound-plan state=none 1 · no-bound-plan state=fallback plan=<p> 1 · bound-unreadable plan=<p> 3 ·
#   no-working-branch plan=<p> 4 (plan gone or no branch)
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

# run_no_branch_why <plan> -> the no-working-branch line, no newline
run_no_branch_why() { printf 'no-working-branch plan=%s' "$1"; }

# plan_working_branch <plan> -> the `working-branch:` key's first word, quotes off, or nothing.
plan_working_branch() {
  local plan="${1:-}" wb
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  wb="$(plan_read_header "$plan" working-branch)" && wb="${wb#*=}"
  wb="${wb%%[[:space:]]*}"
  case "$wb" in [\'\"]*) wb="${wb#?}" ;; esac
  case "$wb" in *[\'\"]) wb="${wb%?}" ;; esac
  printf '%s' "$wb"
}

# rigor_level <word> -> `single` or `double`; rc 1 otherwise. rigor_print <word> -> its `review rigor:` line.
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

# Header fields Step 0 writes, with defaults: review-cadence `once`; fix-policy, a comma set over FIX_POLICY_VOCAB
# (`S1` both reaches, `S1-on` one); fix-cap, a count or <n>% of the ## Tasks rows (2 single, 10% double).
# review_cadence_level <word> -> `once`; rc 1 otherwise.
# fix_policy_bad <set> -> rc 0 when every word is in the vocabulary; else rc 1 and the first word outside it.
# fix_policy_covers <set> <S<n>> <on|off> -> rc 0 when the set names the severity whole or at that reach.
# fix_cap_render <field> <level> <rows> -> the count, a percent of <rows> rounded up, or the level's default; rc 1 else.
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
