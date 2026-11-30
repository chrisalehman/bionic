#!/bin/bash
# payload/scripts/lib/checks.sh — the table of checks: one row per fact bionic needs true on a machine, with its
# read-only detector, its repair party and setup item, and the hint a report carries. doctor.sh and setup.sh both
# read these rows, so the two cannot disagree on what /bionic:setup can fix. A detector never writes: doctor calls
# them all. The party is setup (the row's item clears it), cli (the CLI reinstalls it; deps.sh owns that route) or
# user (the hint is the instruction); only a setup row carries an item. Sourced.

_bionic_checks_self_dir() {
  local self="${BASH_SOURCE[0]}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need detect.sh detect_legacy_hook_files

bionic_need patrol.sh patrol_dead_sessions

# Soft: without notify.sh the notification row reads absent.
bionic_need notify.sh notify_declared || :

# bionic_check_route <party> -> the party's route; nothing for `user`, whose row's hint says what to type.
bionic_check_route() {  # <setup|cli|user>
  case "${1:-}" in
    setup) printf '/bionic:setup' ;;
    cli)   dep_core_repair_route ;;
    user)  printf '' ;;
    *)     return 1 ;;
  esac
  return 0
}

# The walls over acts that cannot be undone. The Bash walls are functions of lib/walls.sh, so the roster is
# read, never sourced, from walls.sh's per-wall table and a row stays per wall.
_bionic_check_walls_file() {  # -> the payload's walls.sh, whichever tree this is
  printf '%s/walls.sh' "$(cd "$(_bionic_checks_self_dir)" && pwd -P)"
}

# `_` -> `-` inverts walls.sh's name mangle; no wall name holds an underscore.
bionic_check_wall_roster() {  # -> the wall names declared by walls.sh
  local f names
  f="$(_bionic_check_walls_file)"
  names="$(grep -o '^BIONIC_WALL_LIBS_[A-Za-z0-9_]*=' "$f" 2>/dev/null \
           | sed -e 's/^BIONIC_WALL_LIBS_//' -e 's/=$//' -e 's/_/-/g' | tr '\n' ' ')"
  names="${names%% }"
  # A payload with no walls.sh names its carrier, so the one row reads what is wrong.
  [ -n "$names" ] || names="$(bionic_check_wall_carrier)"
  printf '%s' "$names"
}

bionic_check_wall_carrier() {  # -> the hook basename that carries the wall functions
  local f c
  f="$(_bionic_check_walls_file)"
  c="$(grep -m1 '^BIONIC_WALL_CARRIER=' "$f" 2>/dev/null \
       | sed -e 's/^BIONIC_WALL_CARRIER=//' -e 's/^["'"'"']//' -e 's/["'"'"']$//')"
  [ -n "$c" ] || c="bash-walls"
  printf '%s' "$c"
}

# The PermissionRequest hook declares nothing in walls.sh and is a row like any wall's.
BIONIC_WALL_HOOKS="$(bionic_check_wall_roster) permission-answer"

bionic_check_payload_root() { plugin_root; }

# bionic_check_wall_want: the hook's BIONIC_LIB_WANT line, else the `lib/<name>.sh` paths it sources.
bionic_check_wall_want() {  # <hook-file> -> space-separated library basenames
  local f="${1:-}" want=""
  want="$(grep -m1 '^[[:space:]]*BIONIC_LIB_WANT=' "$f" 2>/dev/null \
          | sed -e 's/^[[:space:]]*BIONIC_LIB_WANT=//' -e 's/^["'"'"']//' -e 's/["'"'"']$//')"
  if [ -z "$want" ]; then
    want="$(grep -v '^[[:space:]]*#' "$f" 2>/dev/null \
            | grep -oE 'lib/[A-Za-z0-9_.-]+\.sh' \
            | sed 's|^lib/||' | sort -u | tr '\n' ' ')"
  fi
  printf '%s' "$want"
}

# A folded wall's libraries come from walls.sh's table; the carrier's own list is narrower.
bionic_check_wall_libs() {  # <wall name> -> that wall's library basenames
  local w="${1:-}" var libs
  var="BIONIC_WALL_LIBS_$(printf '%s' "$w" | tr '-' '_')"
  libs="$(grep -m1 "^${var}=" "$(_bionic_check_walls_file)" 2>/dev/null \
          | sed -e "s/^${var}=//" -e 's/^["'"'"']//' -e 's/["'"'"']$//')"
  printf '%s' "$libs"
}

bionic_check_wall_file() {  # <wall name> -> the hook file that carries it
  local w="${1:-}" root
  root="$(bionic_check_payload_root)"
  if [ -n "$(bionic_check_wall_libs "$w")" ]; then
    printf '%s/hooks/%s.sh' "$root" "$(bionic_check_wall_carrier)"
  else
    printf '%s/hooks/%s.sh' "$root" "$w"
  fi
}

# The loader names the first wanted library, not the one it could not read; this names that one.
bionic_check_wall_missing_lib() {  # <wanted basenames> -> the first this payload cannot read
  local root f
  root="$(bionic_check_payload_root)"
  for f in ${1:-}; do
    [ -r "${root}/scripts/lib/${f}" ] || { printf '%s' "$f"; return 0; }
  done
  printf ''
}

# Asked through the loader's own stub, in a child whose $0 is the hook; built on first use.
_BIONIC_CHECKS_LOADER_PROBE=""
bionic_check_wall_probe() {  # <hook-file> <wanted basenames> -> lib=…|missing=…|cands=…
  if [ -z "$_BIONIC_CHECKS_LOADER_PROBE" ]; then
    if ! declare -F bionic_loader_pin >/dev/null 2>&1; then
      # shellcheck source=/dev/null
      . "$(cd "$(_bionic_checks_self_dir)" && pwd -P)/loader.sh" 2>/dev/null || return 1
    fi
    _BIONIC_CHECKS_LOADER_PROBE="$(bionic_loader_pin 2>/dev/null)
printf 'lib=%s|missing=%s|cands=%s\\n' \"\$BIONIC_LIB\" \"\$BIONIC_LIB_MISSING\" \"\$BIONIC_LIB_CANDS\""
  fi
  BIONIC_LIB_WANT="${2:-}" bash -c "$_BIONIC_CHECKS_LOADER_PROBE" "$1" 2>/dev/null
}

# A timed hook's time is mostly program starts: lib/ceilings.sh holds each hook's starts and hooks/hooks.json its
# limit. The cost is timed over twenty starts with `time`, which bash 3.2 has; BIONIC_DOCTOR_START_MS plants one.
bionic_check_start_cost_us() {  # -> microseconds one program start costs here; empty when it cannot be timed
  local planted="${BIONIC_DOCTOR_START_MS:-}" prog="" p i t TIMEFORMAT=%3R
  case "$planted" in ''|*[!0-9]*) ;; *) printf '%s' "$((planted * 1000))"; return 0 ;; esac
  for p in /usr/bin/true /bin/true; do [ -x "$p" ] && { prog="$p"; break; }; done
  [ -n "$prog" ] || return 0
  t="$( { time for i in {1..20}; do "$prog"; done; } 2>&1 )"
  t="${t//[.,]/}"
  case "$t" in ''|*[!0-9]*) return 0 ;; esac
  printf '%s' "$((10#$t * 50))"
}

# `<name>|<starts>|<limit s>|<seconds those starts take, one decimal>`, one line for each timed hook whose
# starts at <cost> overrun the limit less the 3 s the hook's own work and the host's start take.
bionic_check_slow_walls() {  # <cost in microseconds> -> zero or more lines
  local us="${1:-}" hooks_json
  local SC_CEILING="" SC_HOOK_FILE=""
  case "$us" in ''|*[!0-9]*) return 0 ;; esac
  hooks_json="$(bionic_check_payload_root)/hooks/hooks.json"
  . "$(bionic_check_payload_root)/scripts/lib/ceilings.sh" 2>/dev/null || return 0
  [ -r "$hooks_json" ] || return 0
  awk -v ceil="$SC_CEILING" -v hk="$SC_HOOK_FILE" -v us="$us" '
    BEGIN {
      n = split(hk, h, " ");   for (i = 1; i <= n; i++) { split(h[i], kv, "="); file[kv[1]] = kv[2] }
      n = split(ceil, c, " "); for (i = 1; i <= n; i++) { split(c[i], kv, "="); starts[kv[1]] = kv[2]; order[i] = kv[1] }
    }
    /"command"/ { cur = ""; for (k in file) if (match($0, "/" file[k] "\\.sh[ \"]")) cur = k; next }
    /"timeout"/ { if (cur != "") { v = $0; gsub(/[^0-9]/, "", v); v += 0; if (!(cur in limit) || v < limit[cur]) limit[cur] = v }; cur = "" }
    END {
      for (i = 1; i <= n; i++) {
        k = order[i]
        if (!(k in file) || !(k in limit)) continue
        if (starts[k] * us <= (limit[k] - 3) * 1000000) continue
        t = int(starts[k] * us / 100000 + 0.5)
        printf "%s|%d|%d|%d.%d\n", k, starts[k], limit[k], int(t / 10), t % 10
      }
    }' "$hooks_json"
}

# bionic_cli_plugin_state <name> -> `<enabled|disabled|absent|unknown>|<id>`, asked of the CLI by the name half of
# `name@marketplace`. Without the CLI or jq the answer is unknown, never absent, so setup offers no install.
bionic_cli_plugin_state() {  # <name>
  local name="${1:-}" json row
  command -v claude >/dev/null 2>&1 || { echo "unknown|"; return 0; }
  command -v jq >/dev/null 2>&1     || { echo "unknown|"; return 0; }
  json="$(claude plugin list --json 2>/dev/null)" || { echo "unknown|"; return 0; }
  [ -n "$json" ] || { echo "unknown|"; return 0; }
  row="$(jq -r --arg n "$name" '
      [ .[]? | select(((.id // "") | split("@")[0]) == $n) ] as $m
      | if ($m | length) == 0 then "absent|"
        else (if ($m[0].enabled // false) then "enabled|" else "disabled|" end) + ($m[0].id // "")
        end' <<< "$json" 2>/dev/null)" || row=""
  case "$row" in
    enabled*|disabled*|absent*) echo "$row" ;;
    *)                          echo "unknown|" ;;
  esac
}

# The duplicate probe costs a bounded CLI call, so it is asked once a process.
_BIONIC_CHECKS_DUPS=""
_BIONIC_CHECKS_DUPS_READ=""
bionic_check_duplicate_lines() {  # -> zero or more `dup=` lines, always exit 0
  if [ -z "$_BIONIC_CHECKS_DUPS_READ" ]; then
    _BIONIC_CHECKS_DUPS="$(detect_plugin_duplicates)"
    _BIONIC_CHECKS_DUPS_READ=1
  fi
  [ -n "$_BIONIC_CHECKS_DUPS" ] && printf '%s\n' "$_BIONIC_CHECKS_DUPS"
  return 0
}

# Each detector takes the row id and returns 0 when the check fires, the fact not true here.

bionic_check_plugin_absent() {
  local state id
  IFS='|' read -r state id <<< "$(bionic_cli_plugin_state bionic)"
  [ "$state" = "absent" ]
}

bionic_check_duplicate() { return 0; }

bionic_check_plugin_disabled() {  # <row id: dependency:<name>>
  local state id
  IFS='|' read -r state id <<< "$(bionic_cli_plugin_state "${1#*:}")"
  [ "$state" = "disabled" ]
}

# An `unknown` presence fires: the step asks anyway.
bionic_check_dep_absent() {  # <row id: tool:<name> | dep:<name>>
  local present
  present="$(check_dep "${1#*:}")" || return 1
  present="${present#present=}"; present="${present%%|*}"
  [ "$present" != "yes" ]
}

# The registry lost the entry and the unpacked files stayed: restorable from the cache, not reinstalled. deps.sh's
# predicate, the one its repair reads.
bionic_check_registry_row_dropped() {  # <row id: registry-row:<name>>
  dep_registry_row_restorable "${1#registry-row:}"
}

bionic_check_env_unwritten() {  # <row id: env:<KEY>>
  local key="${1#env:}" want have
  want="$(env_default "$key")" || return 1
  have="$(env_get "$key" 2>/dev/null)" || have=""
  [ "$have" != "$want" ]
}

# Fires on rc_state's no and stale only: no step can repair another shell, a malformed rc or a path that is no
# file, and a changed block is the user's.
bionic_check_claude_proxy() {
  case "$(rc_state claude-proxy 2>/dev/null)" in no|stale) return 0 ;; esac
  return 1
}

# Fires on absent and edited, which setup replaces; malformed is doctor's to report.
bionic_check_working_principles() {
  case "$(principles_state)" in absent|edited) return 0 ;; esac
  return 1
}

# The notification channel is declared once in `<claude home>/bionic/notify`; this half reads, never sends.
# The string is the one spelling setup writes as the file's `topic-from=` line; the topic itself is never stored.
BIONIC_NOTIFY_TOPIC_FROM="cron.env:BIONIC_NTFY_TOPIC"

bionic_check_notify_file() { notify_file; }  # the channel file's path (notify.sh's)

# bionic_check_notify_reads -> `<VAR> <file>` the channel file names, or nothing when it names none.
bionic_check_notify_reads() {
  local from
  declare -F _notify_value >/dev/null 2>&1 || return 0
  from="$(_notify_value "$(notify_file)" topic-from 2>/dev/null)"
  case "$from" in
    *:*) [ -n "${from%%:*}" ] && [ -n "${from#*:}" ] && printf '%s %s' "${from#*:}" "${from%%:*}" ;;
  esac
  return 0
}

# rc 0 when the variable the default names is set in its file, read as the sender reads it.
bionic_check_notify_topic_set() {
  local nf f pat
  declare -F notify_file >/dev/null 2>&1 || return 1
  nf="$(notify_file)"
  f="${nf%/bionic/notify}/${BIONIC_NOTIFY_TOPIC_FROM%%:*}"
  [ -r "$f" ] || return 1
  pat="^[[:space:]]*(export[[:space:]]+)?${BIONIC_NOTIFY_TOPIC_FROM#*:}=[\"']?[^\"'[:space:]]"
  /usr/bin/grep -Eq "$pat" "$f" 2>/dev/null
}

# declared (the file is there) | offered (a topic to declare against) | absent.
bionic_check_notify_state() {
  declare -F notify_declared >/dev/null 2>&1 || { printf 'absent'; return 0; }
  if notify_declared; then printf 'declared'
  elif bionic_check_notify_topic_set; then printf 'offered'
  else printf 'absent'; fi
  return 0
}

# Fires only when offered: a machine with no topic has nothing setup can do.
bionic_check_notify() {
  [ "$(bionic_check_notify_state)" = "offered" ]
}

# Fires on bionic's retired block, writable and standing alone; a bare line is never removed by any door.
bionic_check_legacy_alias() {
  local line
  line="$(detect_zshrc_legacy_block)"
  # A malformed, unreadable or read-only block is doctor's to name, no step's.
  case "${line#*present=}" in
    yes) markers_writable "$(_detect_shell_rc)" || return 1
         case "$(markers_block_alone "$(_detect_shell_rc)" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END")" in
           alone=yes*) return 0 ;;
         esac
         return 1 ;;
    malformed|not-a-file) return 1 ;;
  esac
  return 1
}

bionic_check_legacy_hooks() {
  local line count
  line="$(detect_legacy_channel_hooks)"; count="${line#*count=}"
  case "$count" in ''|*[!0-9]*|0) return 1 ;; esac
  return 0
}

bionic_check_legacy_skill_copy() {
  local line present
  line="$(detect_legacy_skill_copy)"
  present="${line#*present=}"; present="${present%% *}"
  [ "$present" = "yes" ]
}

# `unknown` is not a question: the step says so and changes nothing.
bionic_check_legacy_hook_files() {
  local line count
  line="$(detect_legacy_hook_files)"; count="${line#*count=}"; count="${count%% *}"
  case "$count" in ''|*[!0-9]*|0) return 1 ;; esac
  return 0
}

bionic_check_legacy_agent_copies() {
  local line present count
  line="$(detect_installed_agent_copies)"
  present="${line#*state=}"; present="${present%% *}"
  [ "$present" = "present" ] || return 1
  count="${line#*drift=}"; count="${count%% *}"
  case "$count" in ''|*[!0-9]*|0) return 1 ;; esac
  return 0
}

bionic_check_legacy_permission_block() {
  bionic_has_permission_block "$(_dep_settings_file)"
}

# No jq is not a question: the step says so and changes nothing.
bionic_check_permission_mode() {
  local settings mode
  command -v jq >/dev/null 2>&1 || return 1
  settings="$(_dep_settings_file)"
  if [ -f "$settings" ]; then
    mode="$(jq -r '.permissions.defaultMode // ""' "$settings" 2>/dev/null)" || mode=""
  else
    mode=""
  fi
  [ "$mode" != "$BIONIC_DEFAULT_PERMISSION_MODE" ]
}

# The status-line command still saying `npx` means ccstatusline is not installed as setup installs it.
bionic_check_statusline_npx() {
  local line
  line="$(detect_statusline_npx_command)"
  [ "${line##*present=}" = "yes" ]
}

# bionic_check_wall_state <wall> -> missing | ok | unloadable=<lib>: the one verdict doctor's row and both row
# detectors read. <lib> is the first wanted basename it did not get, else what the hook declared.
bionic_check_wall_state() {
  local w="${1:-}" f want probe lib miss probe_miss
  f="$(bionic_check_wall_file "$w")"
  [ -r "$f" ] || { printf 'missing'; return 0; }
  want="$(bionic_check_wall_libs "$w")"
  [ -n "$want" ] || want="$(bionic_check_wall_want "$f")"
  probe="$(bionic_check_wall_probe "$f" "$want")"
  lib=""; miss=""
  while IFS= read -r _bcw_f; do
    case "$_bcw_f" in
      lib=*)     lib="${_bcw_f#lib=}" ;;
      missing=*) miss="${_bcw_f#missing=}" ;;
    esac
  done <<<"$(printf '%s' "$probe" | tr '|' '\n')"
  [ -n "$lib" ] && { printf 'ok'; return 0; }
  # The probe decides whether a library resolved; the file to restore is read back here.
  probe_miss="$miss"
  miss="$(bionic_check_wall_missing_lib "$want")"
  [ -n "$miss" ] || miss="$probe_miss"
  [ -n "$miss" ] || miss="${want%% *}"
  [ -n "$miss" ] || miss="the bionic library"
  printf 'unloadable=%s' "$miss"
  return 0
}

bionic_check_wall_missing() {
  local w
  for w in $BIONIC_WALL_HOOKS; do
    [ "$(bionic_check_wall_state "$w")" = "missing" ] && return 0
  done
  return 1
}

bionic_check_wall_unloadable() {
  local w
  for w in $BIONIC_WALL_HOOKS; do
    case "$(bionic_check_wall_state "$w")" in (unloadable=*) return 0 ;; esac
  done
  return 1
}

# Fires on the marker session-start.sh writes when its own sweep failed; residue alone heals at the next start.
# A project row, the reader's to clear.
bionic_check_dead_session_state() {
  local f
  f="$(_bionic_check_sweep_failed_marker)"
  [ -f "$f" ] && [ ! -L "$f" ]
}

_bionic_check_sweep_failed_marker() {  # -> the marker path for the project at $PWD
  local root
  root="$(project_root "$PWD" 2>/dev/null)" || root=""
  [ -n "$root" ] || root="$PWD"
  printf '%s/.bionic/tmp/sweep-failed.state' "$root"
}

# Auto memory still on for this project: an override in its own or local settings, or files the CLI wrote before
# the switch. One row for both, the reader's to clear, the hint built from the facts. The root is the project's,
# since a worktree shares its memory directory; BIONIC_ROOT is taken at its word.
_bionic_check_am_root() {  # -> the project root this row reads
  local root
  if [ -n "${BIONIC_ROOT:-}" ]; then printf '%s' "$BIONIC_ROOT"; return 0; fi
  root="$(project_root "$PWD" 2>/dev/null)" || root=""
  [ -n "$root" ] || root="$PWD"
  printf '%s' "$root"
}

bionic_check_auto_memory_fact() {  # -> env:auto-memory override=… dir=… files=…
  BIONIC_ROOT="$(_bionic_check_am_root)" detect_auto_memory
}

# `dir` is read up to ` files=`, so a path with a space survives.
_bionic_check_am_field() {  # <fact> <override|dir|files>
  local v
  case "${2:-}" in
    override) v="${1#*override=}"; v="${v%% dir=*}" ;;
    dir)      v="${1#* dir=}"; v="${v% files=*}" ;;
    files)    v="${1##* files=}" ;;
    *)        return 1 ;;
  esac
  printf '%s' "$v"
}

bionic_check_auto_memory() {
  local fact o n
  fact="$(bionic_check_auto_memory_fact)"
  o="$(_bionic_check_am_field "$fact" override)"
  n="$(_bionic_check_am_field "$fact" files)"
  case "$o" in none|unknown|'') ;; *) return 0 ;; esac
  case "$n" in ''|*[!0-9]*) return 1 ;; esac
  [ "$n" -gt 0 ]
}

# The hint names the file and key, or the directory and its count, or both; else the standing rule, never empty.
bionic_check_auto_memory_hint() {  # -> the instruction for this project
  local fact o d n out=""
  fact="$(bionic_check_auto_memory_fact)"
  o="$(_bionic_check_am_field "$fact" override)"
  d="$(_bionic_check_am_field "$fact" dir)"
  n="$(_bionic_check_am_field "$fact" files)"
  case "$o" in
    none|unknown|'') ;;
    *) out="edit ${o} (project or local settings): env.${DETECT_AUTO_MEMORY_KEY} must be \"1\"" ;;
  esac
  case "$n" in ''|*[!0-9]*) n=0 ;; esac
  if [ "$n" -gt 0 ] && [ "$d" != "none" ]; then
    case "$d" in "${HOME:-/nonexistent}"/*) d="~${d#"${HOME}"}" ;; esac
    out="${out}${out:+; }archive or delete ${d} ($n $( [ "$n" -eq 1 ] && echo file || echo files))"
  fi
  [ -n "$out" ] || out="keep env.${DETECT_AUTO_MEMORY_KEY} \"1\" in project settings and the memory directory empty"
  printf '%s' "$out"
}

bionic_check_sweep_failed_rc() {
  local f
  f="$(_bionic_check_sweep_failed_marker)"
  [ -f "$f" ] && [ ! -L "$f" ] || { printf ''; return 1; }
  sed -n 's/.*|rc=\([0-9][0-9]*\).*/\1/p' "$f" 2>/dev/null | head -1
}

# One function emits every row, in the order setup's roster lists items. Fields, `|`-separated:
#   id        unique
#   label     doctor's row label, empty when it reaches the reader through a fix line; a labelled row renders only
#             where doctor.sh has a call site for it, which tests/cross-gate-agreement.test.sh §DS holds
#   detector  read-only, 0 when the check fires
#   party     setup | cli | user
#   item      the setup item that clears it, only under setup
#   hint      the party's route, or under user the instruction
_bionic_checks_emit() {  # <id> <label> <detector> <party> <item> <hint>
  printf '%s|%s|%s|%s|%s|%s\n' "$1" "$2" "$3" "$4" "$5" "$6"
}

_bionic_checks_build() {
  local n line bare key r_setup r_cli
  r_setup="$(bionic_check_route setup)"
  r_cli="$(bionic_check_route cli)"

  _bionic_checks_emit "plugin" "" "bionic_check_plugin_absent" "setup" "plugin" "$r_setup"

  # fd 3: stdin is setup's questions.
  while IFS= read -r line <&3; do
    [ -n "$line" ] || continue
    bare="${line#dup=}"; bare="${bare%% *}"
    [ "$bare" = "unknown" ] && continue
    _bionic_checks_emit "duplicate:${bare}" "" "bionic_check_duplicate" "setup" "duplicate:${bare}" "$r_setup"
  done 3< <(bionic_check_duplicate_lines)

  # A core dependency switched off is setup's to flip; one not there at all is the CLI's to reinstall.
  while IFS= read -r n <&3; do
    [ -n "$n" ] || continue
    _bionic_checks_emit "dependency:${n}" "" "bionic_check_plugin_disabled" "setup" "dependency:${n}" "$r_setup"
    _bionic_checks_emit "dep:${n}" "$n" "bionic_check_dep_absent" "cli" "" "$r_cli"
  done 3< <(dep_names_class core)

  while IFS= read -r n <&3; do
    [ -n "$n" ] || continue
    _bionic_checks_emit "tool:${n}" "$n" "bionic_check_dep_absent" "setup" "tool:${n}" "$r_setup"
  done 3< <(dep_names_class basic)
  while IFS= read -r n <&3; do
    [ -n "$n" ] || continue
    _bionic_checks_emit "tool:${n}" "$n" "bionic_check_dep_absent" "setup" "tool:${n}" "$r_setup"
  done 3< <(dep_names_class extra)

  # Only on a machine with the state. The detector is kept on the row, so a repair in this process clears it. A
  # core row is the CLI's; another is setup's extras item, which restores from the cache.
  while IFS= read -r n <&3; do
    [ -n "$n" ] || continue
    bionic_check_registry_row_dropped "registry-row:${n}" || continue
    if [ "$(dep_field "$n" class 2>/dev/null)" = "core" ]; then
      _bionic_checks_emit "registry-row:${n}" "" "bionic_check_registry_row_dropped" "cli" "" "$r_cli"
    else
      _bionic_checks_emit "registry-row:${n}" "" "bionic_check_registry_row_dropped" "setup" "tool:${n}" "$r_setup"
    fi
  done 3< <(dep_names_kind native)

  # One row per name, one item for all; a when-needed dependency gets none.
  for key in $ENV_KEYS; do
    _bionic_checks_emit "env:${key}" "$key" "bionic_check_env_unwritten" "setup" "environment" "$r_setup"
  done

  _bionic_checks_emit "claude-proxy" "claude() shell proxy" "bionic_check_claude_proxy" "setup" "claude-proxy" "$r_setup"
  _bionic_checks_emit "legacy-alias" "legacy .zshrc alias block" "bionic_check_legacy_alias" "setup" "legacy-alias" "$r_setup"
  _bionic_checks_emit "legacy-hooks" "legacy-channel managed hooks" "bionic_check_legacy_hooks" "setup" "legacy-hooks" "$r_setup"
  _bionic_checks_emit "legacy-skill-copy" "legacy installed skill copy" "bionic_check_legacy_skill_copy" "setup" "legacy-skill-copy" "$r_setup"
  _bionic_checks_emit "legacy-hook-files" "legacy hook files" "bionic_check_legacy_hook_files" "setup" "legacy-hook-files" "$r_setup"
  _bionic_checks_emit "legacy-agent-copies" "legacy installed agent copies" "bionic_check_legacy_agent_copies" "setup" "legacy-agent-copies" "$r_setup"

  _bionic_checks_emit "legacy-permission-block" "legacy permission block" "bionic_check_legacy_permission_block" "setup" "legacy-permission-block" "$r_setup"
  _bionic_checks_emit "permission-mode" "default permission mode" "bionic_check_permission_mode" "setup" "permission-mode" "$r_setup"
  _bionic_checks_emit "working-principles" "working principles" "bionic_check_working_principles" "setup" "working-principles" "$r_setup"
  _bionic_checks_emit "notify" "notify channel" "bionic_check_notify" "setup" "notify" "$r_setup"

  _bionic_checks_emit "statusline-npx" "statusLine command" "bionic_check_statusline_npx" "setup" "tool:ccstatusline" "$r_setup"

  # No item, since setup has no project; the hint names the auto-sweep a new session runs.
  _bionic_checks_emit "dead-session-state" "" "bionic_check_dead_session_state" "user" "" "start a new session — its auto-sweep retries this"

  # Labelled: doctor renders it in the project section.
  _bionic_checks_emit "auto-memory" "auto-memory" "bionic_check_auto_memory" "user" "" "$(bionic_check_auto_memory_hint)"

  # A missing or unloadable wall is a broken install, the CLI's to repair.
  _bionic_checks_emit "wall-payload" "" "bionic_check_wall_missing" "cli" "" "$r_cli"
  _bionic_checks_emit "wall-library" "" "bionic_check_wall_unloadable" "cli" "" "$r_cli"
}

# Built once, at source time in the sourcing shell: a cache filled inside a reader's `$( )` dies with it, and the
# build asks the CLI a bounded question.
_BIONIC_CHECKS_TABLE=""
_bionic_checks_ensure() {
  [ -n "$_BIONIC_CHECKS_TABLE" ] && return 0
  # Asked in this shell, so the build and every later reader inherit the answer.
  bionic_check_duplicate_lines >/dev/null
  _BIONIC_CHECKS_TABLE="$(_bionic_checks_build)"
}

# Read with `IFS='|' read`, which forks nothing.
_bionic_check_field() {  # <id> <field index 2..6>
  local id="${1:-}" want="${2:-}" f1 f2 f3 f4 f5 f6
  _bionic_checks_ensure
  while IFS='|' read -r f1 f2 f3 f4 f5 f6; do
    [ "$f1" = "$id" ] || continue
    case "$want" in
      2) printf '%s' "$f2" ;;
      3) printf '%s' "$f3" ;;
      4) printf '%s' "$f4" ;;
      5) printf '%s' "$f5" ;;
      6) printf '%s' "$f6" ;;
      *) return 1 ;;
    esac
    return 0
  done <<<"$_BIONIC_CHECKS_TABLE"
  return 1
}

bionic_check_label()    { _bionic_check_field "${1:-}" 2; }
bionic_check_detector() { _bionic_check_field "${1:-}" 3; }
bionic_check_hint()     { _bionic_check_field "${1:-}" 6; }

bionic_check_dep_hint() {  # <dependency name>
  local n="${1:-}" f1 f2 f3 f4 f5 f6
  _bionic_checks_ensure
  while IFS='|' read -r f1 f2 f3 f4 f5 f6; do
    case "$f1" in
      "tool:${n}"|"dep:${n}") printf '%s' "$f6"; return 0 ;;
    esac
  done <<<"$_BIONIC_CHECKS_TABLE"
  return 1
}

# bionic_check_items -> the item column, blanks dropped, repeats collapsed, in table order.
bionic_check_items() {
  local f1 f2 f3 f4 f5 f6 seen=""
  _bionic_checks_ensure
  while IFS='|' read -r f1 f2 f3 f4 f5 f6; do
    [ -n "$f5" ] || continue
    case "$seen" in *"|${f5}|"*) continue ;; esac
    seen="${seen}|${f5}|"
    printf '%s\n' "$f5"
  done <<<"$_BIONIC_CHECKS_TABLE"
  return 0
}

# rc 0 when any row of the item fires.
bionic_check_item_pending() {  # <setup item>
  local want="${1:-}" f1 f2 f3 f4 f5 f6
  _bionic_checks_ensure
  while IFS='|' read -r f1 f2 f3 f4 f5 f6; do
    [ "$f5" = "$want" ] || continue
    [ -n "$f3" ] || continue
    "$f3" "$f1" && return 0
  done <<<"$_BIONIC_CHECKS_TABLE"
  return 1
}

# Does one named row fire — the same question, asked of a row rather than an item.
bionic_check_fires() {
  local detector
  detector="$(bionic_check_detector "${1:-}")" || return 1
  [ -n "$detector" ] || return 1
  "$detector" "$1"
}

_bionic_checks_ensure
