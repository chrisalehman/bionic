# payload/scripts/lib/observe.sh — the observation: what a stopper can read now of a dispatched agent (its working
# log's mtime and size, the progress artifact, each contracted deliverable, the declared cadence) and the
# `delivered`/`alive`/`idle` class drawn from them, made at the act and never kept. Writes nothing, refuses nothing.
#
#   OBSERVE_ROOT (required) · OBSERVE_SESSION (required; keys the roster) · OBSERVE_TRANSCRIPT · OBSERVE_DOCS_ROOT
#   (what a `record/…` path resolves against) · OBSERVE_ROSTER (default `<root>/.bionic/tmp/roster-<sid>.state`) ·
#   OBSERVE_PROGRESS_ARG, OBSERVE_CLAIMS_ARG override the roster's; empty is not named, unlike named and absent.
#
# [WALL: tests/stop-check.test.sh, tests/stop.test.sh]

# The roster schema read; another's row is not guessed at.
OBSERVE_ROSTER_VERSION="v1"

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need roster.sh roster_open_names
# Operator values on the machine line are folded to one field of at most 400 characters, not refused: it is evidence.
bionic_need fields.sh line_field_v
bionic_need time.sh _time_epoch

# Versioned, so a reader can refuse a shape it does not read.
OBSERVE_MACHINE_SCHEMA="stop-check-observation/v1"

# With no declared cadence. Fifteen minutes fails closed: too generous costs a refused stop and a retry, too mean
# calls a working agent idle and the stop destroys its work.
OBSERVE_CADENCE_DEFAULT_S=900

# file_size <path> -> bytes, 0 when gone.
file_size()  { stat -f %z "$1" 2>/dev/null || stat -c %s "$1" 2>/dev/null || echo 0; }

# agent_log_newest <agent-id> <project-dir> -> the newest `*/subagents/agent-<id>.jsonl` there; rc 1 when none. The
# harness re-files a log under whichever session talks to it now.
agent_log_newest() {
  local id="$1" proj="$2" f newest="" newest_m=-1 m
  [ -n "$id" ] || return 1
  [ -n "$proj" ] && [ -d "$proj" ] || return 1
  for f in "$proj"/*/subagents/"agent-${id}.jsonl"; do
    [ -f "$f" ] || continue
    m="$(file_mtime "$f" || echo 0)"
    case "$m" in ''|*[!0-9]*) m=0 ;; esac
    if [ "$m" -gt "$newest_m" ]; then
      newest="$f"; newest_m="$m"
    fi
  done
  [ -n "$newest" ] || return 1
  printf '%s' "$newest"
  return 0
}

# The CLI's project folder name for a path.
slugify() { printf '%s' "$1" | sed 's/[^a-zA-Z0-9]/-/g'; }

fmt_epoch() { epoch_iso "$1" || printf 'epoch:%s\n' "$1"; }

fmt_age() {  # <seconds> -> "3m 12s"
  local s="$1"
  [ "$s" -lt 0 ] 2>/dev/null && s=0
  if   [ "$s" -lt 60 ];    then printf '%ds\n' "$s"
  elif [ "$s" -lt 3600 ];  then printf '%dm %ds\n' $((s / 60)) $((s % 60))
  elif [ "$s" -lt 86400 ]; then printf '%dh %dm\n' $((s / 3600)) $(((s % 3600) / 60))
  else                          printf '%dd %dh\n' $((s / 86400)) $(((s % 86400) / 3600))
  fi
}

# observe_claims_live <pattern> -> 0 if a process's command line holds it, `ps` where there is no pgrep; 1 otherwise.
observe_claims_live() {
  local pat="$1" procs
  if command -v pgrep >/dev/null 2>&1; then
    pgrep -f -- "$pat" >/dev/null 2>&1
    return $?
  fi
  # Read whole first: a quitting grep SIGPIPEs `ps`, and under pipefail a live process reads absent.
  procs="$(ps -eo command 2>/dev/null)"
  grep -qF -- "$pat" <<< "$procs"
}

# parse_seconds <prose> -> the seconds of its one number-unit pair ("~6m", "5 min", "30–40 minutes" at its generous
# end); rc 1 when unreadable or zero, never a guess. Builtins only: it runs per row.
parse_seconds() {
  local raw="$1" s pair count num top unit mult n line rest to hm nl=$'\n'
  local re='^([0-9]+)([[:space:]]*-[[:space:]]*([0-9]+))?[[:space:]]*(hours?|hrs?|minutes?|mins?|seconds?|secs?|h|m|s)([^a-z0-9]|$)'
  [ -n "$raw" ] || return 1
  s="${raw//\~/ }"; s="${s//–/-}"; s="${s//—/-}"; s="${s//,/ }"
  case "$s" in
    *[![:ascii:]]*) s="$(printf '%s' "$s" | tr '[:upper:]' '[:lower:]')" ;;
    *[ABCDEFGHIJKLMNOPQRSTUVWXYZ]*)
      for n in Aa Bb Cc Dd Ee Ff Gg Hh Ii Jj Kk Ll Mm Nn Oo Pp Qq Rr Ss Tt Uu Vv Ww Xx Yy Zz; do
        s="${s//${n%?}/${n#?}}"
      done ;;
  esac
  # A range in words takes the dash, and hours with their minutes are one number of minutes.
  to='([0-9])[[:space:]]+to[[:space:]]+([0-9])'
  [[ $s =~ $to ]] && s="${s/"${BASH_REMATCH[0]}"/${BASH_REMATCH[1]}-${BASH_REMATCH[2]}}"
  hm='(^|[^-0-9.[:space:]])[[:space:]]*([0-9]+)[[:space:]]*(hours?|hrs?|h)[[:space:]]*([0-9]+)[[:space:]]*(minutes?|mins?|m)([^a-z0-9]|$)'
  [[ $s =~ $hm ]] && s="${s/"${BASH_REMATCH[0]}"/${BASH_REMATCH[1]} $((10#${BASH_REMATCH[2]} * 60 + 10#${BASH_REMATCH[4]}))m${BASH_REMATCH[6]}}"
  count=0; rest="$s$nl"
  while [ -n "$rest" ]; do
    line="${rest%%"$nl"*}"; rest="${rest#*"$nl"}"
    while :; do
      case "$line" in *[0123456789]*) ;; *) break ;; esac
      line="${line#"${line%%[0123456789]*}"}"
      if [[ $line =~ $re ]]; then
        pair="${BASH_REMATCH[0]}"; count=$((count + 1))
        num="${BASH_REMATCH[1]}"; top="${BASH_REMATCH[3]}"; unit="${BASH_REMATCH[4]}"
        line="${line:${#pair}}"
      else
        line="${line#"${line%%[!0123456789]*}"}"
      fi
    done
  done
  [ "$count" -eq 1 ] || return 1
  [ "${top:-0}" -gt "$num" ] && num="$top"
  [ "$num" -gt 0 ] || return 1
  case "$unit" in
    h|hr|hrs|hour|hours)         mult=3600 ;;
    m|min|mins|minute|minutes)   mult=60 ;;
    s|sec|secs|second|seconds)   mult=1 ;;
    *) return 1 ;;
  esac
  # Refuse what the walk skipped: a decimal ("0.5h" matches "5h"), a number outside the pair.
  case "$s" in *[0123456789].[0123456789]*) return 1 ;; esac
  case "${s/"$pair"/}" in *[0123456789]*) return 1 ;; esac
  printf '%s' "$((10#$num * mult))"
}

# observe_abs_path <path> -> absolute: `record/…` under the docs root, other relative paths under the root; no verdict.
observe_abs_path() {
  case "$1" in
    /*)       printf '%s\n' "$1" ;;
    record/*) printf '%s/%s\n' "${OBSERVE_DOCS_ROOT:-$OBSERVE_ROOT}" "$1" ;;
    *)        printf '%s/%s\n' "${OBSERVE_ROOT:-.}" "$1" ;;
  esac
}

# observe_roster_walk <key> -> OBS_ROW_BY_ID, OBS_ROW_BY_NAME, OBS_ROW_WITH_ID: the contract and the id can sit on two
# rows. An id counts only on a `confirmed` or `identified` row.
OBS_ROW_BY_ID=""; OBS_ROW_BY_NAME=""; OBS_ROW_WITH_ID=""
observe_roster_walk() {
  local key="$1" rows f="$OBSERVE_ROSTER"
  OBS_ROW_BY_ID=""; OBS_ROW_BY_NAME=""; OBS_ROW_WITH_ID=""
  [ -n "$f" ] || return 0
  [ -f "$f" ] || return 0
  [ -L "$f" ] && return 0
  # Unread, not failing: the shell's error would land on a gate's stderr.
  [ -r "$f" ] || return 0
  rows="$(OBS_WK="$key" OBS_WV="roster-state/${OBSERVE_ROSTER_VERSION}|" awk "$_ROSTER_OPEN_AWK"'
    index($0, ENVIRON["OBS_WV"]) != 1 { next }
    {
      k = ENVIRON["OBS_WK"]
      id = _roster_kv($0, "agent_id"); nm = _roster_kv($0, "name"); st = _roster_kv($0, "status")
      if (st == "confirmed" || st == "identified") {
        if (id != "" && id == k) by_id = $0
        if (id != "" && nm != "" && nm == k) with_id = $0
      }
      if (nm != "" && nm == k) by_name = $0
    }
    END { print by_id; print by_name; print with_id }' "$f" 2>/dev/null)"
  { IFS= read -r OBS_ROW_BY_ID; IFS= read -r OBS_ROW_BY_NAME; IFS= read -r OBS_ROW_WITH_ID; } <<< "$rows"
  return 0
}

# observe_agent <typed-target> [deliverable …] -> rc 1 when the target resolves to no agent id; the answers:
#   OBS_OK OBS_NAME OBS_ID · OBS_ADOPTED_FROM (the launching session) · OBS_SESSION (where its log is filed) · OBS_ROW
#   · OBS_LOG OBS_LOG_MTIME OBS_LOG_SIZE OBS_LOG_AGE · OBS_DELIVERABLES (`<state>:<path>`, comma-joined) OBS_DELIV_PATHS
#   OBS_DELIV_STATE (delivered|pending|none) OBS_DELIV_SOURCE (args|roster|none) OBS_DELIV_MISMATCH · OBS_PROGRESS
#   OBS_PROGRESS_ABS OBS_PROGRESS_STATE OBS_PROGRESS_MTIME OBS_PROGRESS_AGE OBS_PROGRESS_SOURCE OBS_PROGRESS_MISMATCH
#   OBS_PROGRESS_NAMED · OBS_CLAIMS OBS_CLAIMS_SOURCE OBS_CLAIMS_NAMED · OBS_CADENCE (prose) OBS_CADENCE_S
#   OBS_CADENCE_SOURCE (roster|default) · OBS_CLASS OBS_CLASSIFICATION · OBS_TYPE OBS_MODEL OBS_DESC (`—` unreadable)
#   · OBS_NOW, the epoch every age is against.
observe_agent() {
  local target="$1"; shift
  local target_base typed_row aid dp d dsize dmtime pabs

  OBS_OK=0; OBS_ROW=""; OBS_NAME=""; OBS_ID=""; OBS_ADOPTED_FROM=""
  OBS_SESSION=""; OBS_LOG=""; OBS_LOG_MTIME=0; OBS_LOG_SIZE=0; OBS_LOG_AGE=0
  OBS_DELIVERABLES=""; OBS_DELIV_PATHS=""; OBS_DELIV_STATE="none"; OBS_DELIV_SOURCE="none"
  OBS_DELIV_MISMATCH=""; OBS_PROGRESS=""; OBS_PROGRESS_ABS=""; OBS_PROGRESS_STATE="unnamed"
  OBS_PROGRESS_MTIME=0; OBS_PROGRESS_AGE=0; OBS_PROGRESS_SOURCE="none"
  OBS_PROGRESS_MISMATCH=""; OBS_PROGRESS_NAMED=0; OBS_CLAIMS=""; OBS_CLAIMS_SOURCE="none"
  OBS_CLAIMS_NAMED=0; OBS_CADENCE=""; OBS_CADENCE_S="$OBSERVE_CADENCE_DEFAULT_S"
  OBS_CADENCE_SOURCE="default"; OBS_CLASS="idle"; OBS_CLASSIFICATION="ours"
  OBS_OURS_BECAUSE=""; OBS_TYPE="—"; OBS_MODEL="—"; OBS_DESC="—"
  OBS_TYPED="$target"
  OBS_NOW=$(date -u +%s)

  [ -n "${OBSERVE_ROSTER:-}" ] || OBSERVE_ROSTER="$(roster_path "$OBSERVE_ROOT" "$OBSERVE_SESSION")"

  # A name, an agent id, or `name@team`, compared literally.
  target_base="${target%@*}"
  [ -n "$target_base" ] || target_base="$target"

  observe_roster_walk "$target_base"
  # An agent id resolves to its own row, never its name's last.
  typed_row=""
  if [ -n "$OBS_ROW_BY_ID" ]; then
    typed_row="$OBS_ROW_BY_ID"
    target_base=$(line_field "$OBS_ROW_BY_ID" name)
    observe_roster_walk "$target_base"
  fi
  OBS_NAME="$target_base"
  OBS_ROW="$OBS_ROW_BY_NAME"
  aid=$(line_field "$OBS_ROW_WITH_ID" agent_id)
  OBS_ADOPTED_FROM=$(line_field "$OBS_ROW" adopted_from)
  if [ -n "$typed_row" ]; then
    OBS_ROW="$typed_row"
    aid=$(line_field "$typed_row" agent_id)
    OBS_ADOPTED_FROM=$(line_field "$typed_row" adopted_from)
  fi
  case "$OBS_ADOPTED_FROM" in *[!A-Za-z0-9-]*) OBS_ADOPTED_FROM="" ;; esac
  OBS_ID="$aid"

  # A working log is filed under the agent's id.
  [ -n "$OBS_ID" ] || return 1

  # `adopted_from` names the launcher, not where the live log is.
  local proj_dir="${OBSERVE_TRANSCRIPT%/*}" found_log="" found_sid="" session_dir
  found_log="$(agent_log_newest "$OBS_ID" "$proj_dir")" || found_log=""
  if [ -n "$found_log" ]; then
    found_sid="$(basename "$(dirname "$(dirname "$found_log")")")"
    OBS_LOG="$found_log"
    OBS_META="${found_log%.jsonl}.meta.json"
    OBS_SESSION="$found_sid"
  else
    # Nothing written yet: name where the log will land.
    session_dir="${OBSERVE_TRANSCRIPT%.jsonl}"
    [ -n "$OBS_ADOPTED_FROM" ] && session_dir="${proj_dir}/$OBS_ADOPTED_FROM"
    OBS_LOG="$session_dir/subagents/agent-${OBS_ID}.jsonl"
    OBS_META="$session_dir/subagents/agent-${OBS_ID}.meta.json"
    OBS_SESSION="${OBS_ADOPTED_FROM:-$OBSERVE_SESSION}"
  fi

  OBS_OURS_BECAUSE="the harness reports it as a teammate of this session (roster-${OBSERVE_SESSION}.state carries its row)"
  if [ -n "$OBS_ADOPTED_FROM" ]; then
    OBS_OURS_BECAUSE="this session ADOPTED it (adopted_from=${OBS_ADOPTED_FROM}); the harness reports it as a teammate, and its working log was found under session ${OBS_SESSION}"
  fi

  # Display only; the stop gate does not load agents.sh.
  if type -t live_agents >/dev/null 2>&1 && [ -n "${OBSERVE_TRANSCRIPT:-}" ]; then
    OBS_TYPE=$(live_agents "$OBSERVE_TRANSCRIPT" 2>/dev/null \
      | awk -F'|' -v n="$OBS_NAME" '$1==n {print $2; exit}')
    [ -n "$OBS_TYPE" ] || OBS_TYPE="—"
  fi
  OBS_MODEL=$(jq -r '.model // "—"' "$OBS_META" 2>/dev/null)
  [ -n "$OBS_MODEL" ] || OBS_MODEL="—"
  OBS_DESC=$(jq -r '.description // "—"' "$OBS_META" 2>/dev/null)
  [ -n "$OBS_DESC" ] || OBS_DESC="—"

  # The roster's contract; an argument overrides.
  local r_deliv r_prog r_claims r_cad joined
  r_deliv=""; r_prog=""; r_claims=""; r_cad=""
  if [ -n "$OBS_ROW" ]; then
    r_deliv=$(line_field "$OBS_ROW" deliverable)
    r_prog=$(line_field "$OBS_ROW" progress)
    r_claims=$(line_field "$OBS_ROW" claims)
    r_cad=$(line_field "$OBS_ROW" cadence)
  fi

  if [ "$#" -gt 0 ]; then
    OBS_DELIV_SOURCE="args"
    joined=$(IFS=,; echo "$*")
    if [ -n "$r_deliv" ] && [ "$joined" != "$r_deliv" ]; then OBS_DELIV_MISMATCH="$r_deliv"; fi
  elif [ -n "$r_deliv" ]; then
    OBS_DELIV_SOURCE="roster"
    # Globbing off, or `docs/*.md` would expand against the cwd.
    local oldifs="$IFS"; IFS=','; set -f; set -- $r_deliv; set +f; IFS="$oldifs"
  fi

  if [ -n "${OBSERVE_PROGRESS_ARG:-}" ]; then
    OBS_PROGRESS="$OBSERVE_PROGRESS_ARG"; OBS_PROGRESS_NAMED=1; OBS_PROGRESS_SOURCE="args"
    if [ -n "$r_prog" ] && [ "$OBS_PROGRESS" != "$r_prog" ]; then OBS_PROGRESS_MISMATCH="$r_prog"; fi
  elif [ -n "$r_prog" ]; then
    OBS_PROGRESS="$r_prog"; OBS_PROGRESS_NAMED=1; OBS_PROGRESS_SOURCE="roster"
  fi

  if [ -n "${OBSERVE_CLAIMS_ARG:-}" ]; then
    OBS_CLAIMS="$OBSERVE_CLAIMS_ARG"; OBS_CLAIMS_NAMED=1; OBS_CLAIMS_SOURCE="args"
  elif [ -n "$r_claims" ]; then
    OBS_CLAIMS="$r_claims"; OBS_CLAIMS_NAMED=1; OBS_CLAIMS_SOURCE="roster"
  fi

  # An unreadable cadence falls back to the default.
  if [ -n "$r_cad" ]; then
    OBS_CADENCE="$r_cad"
    local cad_s
    cad_s=$(parse_seconds "$r_cad") && [ -n "$cad_s" ] && {
      OBS_CADENCE_S="$cad_s"; OBS_CADENCE_SOURCE="roster"
    }
  fi

  # Evidence 1: the working log, written by working.
  if [ -f "$OBS_LOG" ]; then
    OBS_LOG_MTIME=$(file_mtime "$OBS_LOG" || echo 0)
    OBS_LOG_SIZE=$(file_size "$OBS_LOG")
    OBS_LOG_AGE=$((OBS_NOW - OBS_LOG_MTIME))
    [ "$OBS_LOG_AGE" -lt 0 ] && OBS_LOG_AGE=0
  fi

  # Evidence 2: the deliverables. An empty file is no delivery.
  local pending=0 seen=0
  if [ "$#" -gt 0 ]; then
    for d in "$@"; do
      seen=$((seen + 1))
      dp="$(observe_abs_path "$d")"
      OBS_DELIV_PATHS="${OBS_DELIV_PATHS:+$OBS_DELIV_PATHS,}$d"
      if [ -f "$dp" ]; then
        dsize=$(file_size "$dp"); dmtime=$(file_mtime "$dp" || echo 0)
        if [ "$dsize" -eq 0 ]; then
          OBS_DELIVERABLES="${OBS_DELIVERABLES:+$OBS_DELIVERABLES,}empty:$(line_field_clean "$d" 400)"
          pending=$((pending + 1))
        else
          OBS_DELIVERABLES="${OBS_DELIVERABLES:+$OBS_DELIVERABLES,}present:$(line_field_clean "$d" 400)"
        fi
      elif [ -d "$dp" ]; then
        OBS_DELIVERABLES="${OBS_DELIVERABLES:+$OBS_DELIVERABLES,}dir:$(line_field_clean "$d" 400)"
      else
        OBS_DELIVERABLES="${OBS_DELIVERABLES:+$OBS_DELIVERABLES,}absent:$(line_field_clean "$d" 400)"
        pending=$((pending + 1))
      fi
    done
  fi
  if [ "$seen" -eq 0 ]; then
    OBS_DELIV_STATE="none"
  elif [ "$pending" -eq 0 ]; then
    OBS_DELIV_STATE="delivered"
  else
    OBS_DELIV_STATE="pending"
  fi

  # Evidence 3: the progress artifact, the channel a long command leaves when the log goes quiet.
  if [ "$OBS_PROGRESS_NAMED" -eq 1 ]; then
    pabs="$(observe_abs_path "$OBS_PROGRESS")"
    OBS_PROGRESS_ABS="$pabs"
    if [ -e "$pabs" ]; then
      OBS_PROGRESS_STATE="present"
      OBS_PROGRESS_MTIME=$(file_mtime "$pabs" || echo 0)
      OBS_PROGRESS_AGE=$((OBS_NOW - OBS_PROGRESS_MTIME))
      [ "$OBS_PROGRESS_AGE" -lt 0 ] && OBS_PROGRESS_AGE=0
    else
      OBS_PROGRESS_STATE="absent"
    fi
  fi

  observe_class >/dev/null
  OBS_OK=1
  return 0
}

# observe_class -> OBS_CLASS, printed: `delivered`, every deliverable there and non-empty (it outranks alive: a stop
# asks whether it destroys work nobody has); `alive`, the log or progress written within the cadence; else `idle`.
observe_class() {
  OBS_CLASS="idle"
  if [ "${OBS_DELIV_STATE:-none}" = "delivered" ]; then
    OBS_CLASS="delivered"
  elif [ "${OBS_LOG_MTIME:-0}" -gt 0 ] && [ "${OBS_LOG_AGE:-0}" -le "${OBS_CADENCE_S:-900}" ]; then
    OBS_CLASS="alive"
  elif [ "${OBS_PROGRESS_STATE:-unnamed}" = "present" ] \
    && [ "${OBS_PROGRESS_AGE:-0}" -le "${OBS_CADENCE_S:-900}" ]; then
    OBS_CLASS="alive"
  fi
  printf '%s\n' "$OBS_CLASS"
  return 0
}

# observe_machine_line -> the line a machine reads, the identity resolved, so no reader resolves it again.
observe_machine_line() {
  printf '%s|target=%s|typed=%s|log=%s|mtime=%s|size=%s|deliverables=%s|progress=%s|progress_mtime=%s|progress_state=%s|classification=%s|deliverable_source=%s|progress_source=%s\n' \
    "$OBSERVE_MACHINE_SCHEMA" \
    "$(line_field_clean "$OBS_ID" 400)" \
    "$(line_field_clean "$OBS_TYPED" 400)" \
    "$(line_field_clean "$OBS_LOG" 400)" \
    "$OBS_LOG_MTIME" \
    "$OBS_LOG_SIZE" \
    "$OBS_DELIVERABLES" \
    "$(line_field_clean "$OBS_PROGRESS" 400)" \
    "$OBS_PROGRESS_MTIME" \
    "$OBS_PROGRESS_STATE" \
    "$(line_field_clean "$OBS_CLASSIFICATION" 400)" \
    "$(line_field_clean "$OBS_DELIV_SOURCE" 400)" \
    "$(line_field_clean "$OBS_PROGRESS_SOURCE" 400)"
}

# The look in one line: the four facts the class was made of, for a refusal and a permitted stop alike.
observe_look_line() {
  local log_age="(no working log on disk yet)" prog deliv
  [ "${OBS_LOG_MTIME:-0}" -gt 0 ] && log_age="age $(fmt_age "${OBS_LOG_AGE:-0}")"
  prog="${OBS_PROGRESS_STATE:-unnamed}"
  [ "$prog" = "present" ] && prog="present, age $(fmt_age "${OBS_PROGRESS_AGE:-0}")"
  case "${OBS_DELIV_STATE:-none}" in
    none) deliv="deliverable: (none contracted)" ;;
    *)    deliv="deliverable ${OBS_DELIV_STATE}: ${OBS_DELIV_PATHS}" ;;
  esac
  printf 'log %s (%s) · progress %s%s · %s · cadence %ss (%s)\n' \
    "${OBS_LOG}" "$log_age" \
    "$prog" \
    "${OBS_PROGRESS:+ ${OBS_PROGRESS}}" \
    "$deliv" \
    "${OBS_CADENCE_S:-900}" "${OBS_CADENCE_SOURCE:-default}"
}
