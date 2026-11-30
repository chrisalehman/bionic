# payload/scripts/lib/binding.sh — the one writer of the session marker,
# `<root>/.bionic/tmp/engaged-<sid>.state`, which points every wall at a plan. Every doubt resolves
# to not writing; nothing is printed. Needs run.sh sourced first. [WALL: tests/binding.test.sh]
#
#   BIND_REFUSAL — why, beside the status; cleared on entry:
#     1 sid                 the sid is empty, `unknown`, or outside [A-Za-z0-9_-]
#     2 marker-dir-symlink  `.bionic` or `.bionic/tmp` on the marker's own path is a link
#     3 marker-symlink      the marker file itself is a link
#     4 unresolvable        the plan is not an absolute path whose directory resolves
#     5 not-an-open-run     the plan resolves and is not in `open_runs "$root"`
#     6 write-failed        the write failed (status 2: a broken tree, not a refusal)
#     7 record-failed       the record beside the seal could not be written (status 2)
#
# Each binding is also recorded beside the seal (lib/seal.sh), which `session_plan` believes over the
# marker. The act that binds a plan appends one `session=<sid> by=<act>` bind event to the run's log.
#
# BASH 3.2. Sourcing runs only the loader's bootstrap and prints nothing.
#
# [WALL: tests/engage.test.sh]
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh _time_epoch || :

# _bind_resolve <abs-path> -> the path with its directory resolved and its leaf left alone, as
# `open_runs` reports it; exit 1 on a relative or unresolvable path.
_bind_resolve() {
  local p="$1" d b
  case "$p" in /*) ;; *) return 1 ;; esac
  d=$(dirname "$p")
  b=$(basename "$p")
  d=$(cd "$d" 2>/dev/null && pwd -P) || return 1
  case "$d" in
    /) printf '/%s\n' "$b" ;;
    *) printf '%s/%s\n' "$d" "$b" ;;
  esac
}

# bind_delivered <root> <resolved plan> -> 0 when the plan is the root's and delivered; 1 otherwise.
bind_delivered() {
  local root="$1" want="$2" droot f c
  droot=$(docs_root "$root") || return 1
  while IFS= read -r -d '' f; do
    c=$(_bind_resolve "$f") || continue
    [ "$c" = "$want" ] || continue
    case "$(run_step "$f" 2>/dev/null)" in *state=delivered*) return 0 ;; esac
    return 1
  done < <(_run_candidates "$droot")
  return 1
}

# bind_plan <root> <sid> <plan|none> [<act>] -> the session's binding, and with an act and a plan
# the run's bind event (which never changes the status).
#   0  written: exactly `plan=<value>\nengaged_at=<iso>\n`, mode 600, <value> the plan's canonical
#      spelling or `none`; engaged_at is carried from the marker on disk, minted only when absent
#   1  refused (BIND_REFUSAL): the plan must be an open run of the root, or with the act `bind` a
#      delivered one (BIND_DELIVERED=yes, read `bound-closed`); `none` is always accepted
#   2  the write itself failed (unwritable tree, a directory in the way, no clock)
bind_plan() {
  local root="$1" sid="$2" plan="$3" act="${4:-}"
  local path
  BIND_REFUSAL=""; BIND_SESSION=""; BIND_DELIVERED=""
  path=$(engaged_marker_path "$root" "$sid") || { BIND_REFUSAL="sid"; return 1; }

  local mtmp mbio
  mtmp=$(dirname "$path")
  mbio=$(dirname "$mtmp")
  if [ -L "$mtmp" ] || [ -L "$mbio" ]; then BIND_REFUSAL="marker-dir-symlink"; return 1; fi

  # Refused before anything is read from it, and again just before the write.
  [ -L "$path" ] && { BIND_REFUSAL="marker-symlink"; return 1; }

  local value="$plan"
  if [ "$plan" != "none" ]; then
    local want found=0
    want=$(_bind_resolve "$plan") || { BIND_REFUSAL="unresolvable"; return 1; }
    if run_open_member "$root" "$want"; then
      found=1
    elif [ "$act" = bind ] && bind_delivered "$root" "$want"; then
      found=1; BIND_DELIVERED=yes
    fi
    if [ "$found" -eq 0 ]; then
      BIND_REFUSAL="not-an-open-run"; return 1
    fi
    value="$want"
  fi

  local stamp=""
  if [ -f "$path" ]; then
    local lines
    lines=$(_run_lines "$path")
    stamp=$(grep -m1 -E '^engaged_at=' <<< "$lines" | sed -E 's/^engaged_at=//')
  fi
  if [ -z "$stamp" ]; then
    stamp=$(iso_now 2>/dev/null) || stamp=""
    [ -n "$stamp" ] || { BIND_REFUSAL="write-failed"; return 2; }
  fi

  # Tested again: a link planted while the open-run walk ran would be followed by `>`.
  [ -L "$path" ] && { BIND_REFUSAL="marker-symlink"; return 1; }

  # umask in a subshell, so it does not leak; chmod because `>` keeps an existing file's mode.
  ( umask 077; printf 'plan=%s\nengaged_at=%s\n' "$value" "$stamp" > "$path" ) 2>/dev/null \
    || { BIND_REFUSAL="write-failed"; return 2; }
  chmod 600 "$path" 2>/dev/null || :
  _bind_record "$root" "$sid" "$value" || { BIND_REFUSAL="record-failed"; return 2; }
  if [ -n "$act" ] && [ "$value" != "none" ]; then
    bind_record_session "$value" "$sid" "$act" || :
  fi
  return 0
}

# _bind_record <root> <sid> <plan|none> -> 0 recorded or nowhere to record; 1 not written, and the
# standing record is removed so the marker answers.
_bind_record() {
  local rc=0
  bionic_need seal.sh seal_binding_put || return 0
  seal_binding_put "$1" "$2" "$3" || rc=$?
  case "$rc" in
    0|2) return 0 ;;
  esac
  seal_binding_drop "$1" "$2" || :
  return 1
}

BIND_SESSION_ACTS="engage bind write"

# bind_sessions <plan> [<root>] -> the sessions the run holds, one per line, in bind order; exit 1
# when the plan is no readable file. With <root>, a line prints bare only when that session's
# marker names this plan, else `<sid> (no binding act)`: a bind event can be typed by hand.
bind_sessions() {  # <plan> [<root>]
  local plan="${1:-}" root="${2:-}" want sid op
  [ -n "$plan" ] && [ -f "$plan" ] && [ -r "$plan" ] || return 1
  if [ -z "$root" ]; then _bind_session_ids "$plan"; return 0; fi
  case "$plan" in /*) ;; *) plan="$PWD/$plan" ;; esac
  want=$(_bind_resolve "$plan") || want=""
  _bind_session_ids "$plan" | while IFS= read -r sid; do
    if [ -n "$want" ] && declare -F session_plan >/dev/null 2>&1 \
       && op=$(session_plan "$root" "$sid") && op=$(_bind_resolve "$op") && [ "$op" = "$want" ]; then
      printf '%s\n' "$sid"
      continue
    fi
    printf '%s (no binding act)\n' "$sid"
  done
}

_bind_session_ids() {
  bionic_need proof.sh proof_sessions_held && bionic_need fields.sh line_field_v || return 0
  proof_sessions_held "$1" 2>/dev/null | awk -F'|' "$_LINE_FIELDS_AWK"'
    { s = line_kv("session") } s ~ /^[A-Za-z0-9_-]+$/ && s != "unknown" && !(s in got) { got[s] = 1; print s }'
}

# bind_record_session <plan> <sid> <act> -> the bind event appended once. 0 recorded · 1 present ·
# 2 act (not in BIND_SESSION_ACTS) · 3 failed; BIND_SESSION names which (`failed`: the marker
# stands). Presence is read from the whole list, never a pipe quit early under `pipefail`.
bind_record_session() {  # <plan> <sid> <act>
  local plan="${1:-}" sid="${2:-}" act="${3:-}" ids nl=$'\n'
  BIND_SESSION=""
  case "$act" in ''|*[!a-z]*) BIND_SESSION="act"; return 2 ;; esac
  case " $BIND_SESSION_ACTS " in *" $act "*) ;; *) BIND_SESSION="act"; return 2 ;; esac
  case "$sid" in ''|unknown|*[!A-Za-z0-9_-]*) BIND_SESSION="failed"; return 3 ;; esac
  [ -f "$plan" ] || { BIND_SESSION="failed"; return 3; }
  ids=$(bind_sessions "$plan") || ids=""
  case "$nl$ids$nl" in *"$nl$sid$nl"*) BIND_SESSION="present"; return 1 ;; esac
  bionic_need proof.sh proof_bind_event && proof_bind_event "$plan" "$sid" "$act" || { BIND_SESSION="failed"; return 3; }
  BIND_SESSION="recorded"
  return 0
}

# run_bind_lineage <plan abs|""> <self sid> -> `bind_sessions`, then <self sid>; memoised per process.
_RUN_LINEAGE_KEY=""; _RUN_LINEAGE=""
run_bind_lineage() {
  local plan="${1:-}" self="${2:-}" out=""
  if [ "$_RUN_LINEAGE_KEY" = "$plan|$self" ]; then printf '%s\n' "$_RUN_LINEAGE"; return 0; fi
  if [ -n "$plan" ] && [ -f "$plan" ] && declare -F bind_sessions >/dev/null 2>&1; then
    out="$(bind_sessions "$plan" 2>/dev/null)"
  fi
  if [ -n "$out" ]; then _RUN_LINEAGE="$out
$self"; else _RUN_LINEAGE="$self"; fi
  _RUN_LINEAGE_KEY="$plan|$self"
  printf '%s\n' "$_RUN_LINEAGE"
}

# bind_holders <root> <sid> <plan> -> 0 and BIND_HOLDERS = the other sessions whose marker names
# <plan>, one per line; 1 and empty when none does.
bind_holders() {  # <root> <sid> <plan>
  local root="$1" self="$2" plan="$3"
  local mine dir want f base osid op
  BIND_HOLDERS=""
  mine=$(engaged_marker_path "$root" "$self") || return 1
  want=$(_bind_resolve "$plan") || return 1
  dir=$(dirname "$mine")
  { _run_seal && seal_binding_warm "$root"; } >/dev/null 2>&1 || :
  for f in "$dir"/engaged-*.state; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    base="${f##*/}"; osid="${base#engaged-}"; osid="${osid%.state}"
    [ "$osid" != "$self" ] || continue
    [ "$(engaged_marker_path "$root" "$osid" 2>/dev/null)" = "$f" ] || continue
    op=$(session_plan "$root" "$osid") || continue
    op=$(_bind_resolve "$op") || continue
    [ "$op" = "$want" ] || continue
    BIND_HOLDERS="${BIND_HOLDERS}${BIND_HOLDERS:+
}${osid}"
  done
  [ -n "$BIND_HOLDERS" ]
}
