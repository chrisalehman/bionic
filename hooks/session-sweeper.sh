#!/bin/bash
# hooks/session-sweeper.sh — the landing verdict, and the ack that closes a row. Registered on no
# channel; one question an invocation, a read of disk state, no process held open.
# [WALL: tests/session-sweeper.test.sh]
#
#     bash <plugin-root>/hooks/session-sweeper.sh verdict [<name>]
#     bash <plugin-root>/hooks/session-sweeper.sh ack <name> [<name> ...] [--by human|patrol] [--reason <word>]
#
# VERDICT asks whether a row's contract landed. Its states, in precedence order:
#
#     WAIVED      the brief waived this contract, and declared no artifact beside it
#     AMBIGUOUS   two or more contracts share this name; none of them is judged
#     MET         every declared artifact is on disk, non-empty, written after the launch,
#                 and the agent said it finished
#     FOLLOW-UP   MET, but the orchestrator has sent the agent a message it has not answered
#                 (never a row the ack has already closed: a send after the close is ignored)
#     STILL-LIVE  not landed, but the row's own claimed process or progress says it is working
#     UNMET       declared, not delivered, nothing running
#
# ACK closes a row by name. It never changes a state (an ack over UNMET warns); it rides beside it
# as `acked=`.
#
# FILES, under .bionic/tmp/: roster-<session>.state (roster-state/v1, hooks/dispatch-preflight.sh's)
# is read; sweeper-<session>.state, the append-only ack ledger, is this script's.
#
# Exit codes:
#   0 — verdict found no UNMET row (including: no rows at all, or no row of that name);
#       ack recorded (ALWAYS, including a name no roster row carries)
#   1 — verdict found at least one UNMET row
#   2 — usage error, or a refusal (a state path is a symbolic link, or is unwritable)
#   3 — no session key; nothing read, nothing written
#
# Session key: CLAUDE_CODE_SESSION_ID. A symlink on any written path is refused.

set -u

LEDGER_SCHEMA="sweeper-ledger/v1"
VERDICT_SCHEMA="landing-verdict/v1"
# hooks/dispatch-preflight.sh's roster constants; this script only reads rosters.
ROSTER_VERSION="v1"
ROSTER_PREFIX="roster-"
ROSTER_SUFFIX=".state"

# The usage names the copy that ran; CLAUDE_PLUGIN_ROOT is unset outside a plugin context.
HOOK_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$(dirname "$0")"
ACK_COMMAND="bash ${HOOK_DIR}/session-sweeper.sh ack"
VERDICT_COMMAND="bash ${HOOK_DIR}/session-sweeper.sh verdict"

say()  { printf 'sweeper: %s\n' "$1"; }
die()  { printf 'sweeper: %s\n' "$1" >&2; }

usage() {  # [message]
  [ $# -gt 0 ] && die "$1"
  die "Usage:"
  die "  $VERDICT_COMMAND [<name>]         did the contract land? (read-only)"
  die "  $ACK_COMMAND <name> [<name> ...] [--by human|patrol] [--reason <word>]"
  die "        close those rows: done, verified"
  exit 2
}

[ $# -ge 1 ] || usage "no verb given."
VERB="$1"; shift
VERDICT_NAME=""

# Who closed the row, and why. The row is closed for every reader either way.
ACK_BY="human"
ACK_REASON=""
ACK_NAMES=()
case "$VERB" in
  ack)
    [ $# -ge 1 ] || usage "ack needs at least one roster row name."
    # Flags are parsed off, so a mistyped flag never closes a row called `--bye`.
    while [ $# -gt 0 ]; do
      case "$1" in
        --by)
          [ $# -ge 2 ] || usage "--by needs a value."
          case "$2" in
            human|patrol) ACK_BY="$2" ;;
            *) usage "--by takes human or patrol; got '$2'." ;;
          esac
          shift 2 ;;
        --reason)
          [ $# -ge 2 ] || usage "--reason needs a value."
          # One word: the value is a key on a `|`-delimited line that machines split.
          case "$2" in
            ''|*[[:space:]]*|*"|"*) usage "--reason takes one word; got '$2'." ;;
            *) ACK_REASON="$2" ;;
          esac
          shift 2 ;;
        -*) usage "unknown argument: $1" ;;
        *) ACK_NAMES+=("$1"); shift ;;
      esac
    done
    [ "${#ACK_NAMES[@]}" -ge 1 ] || usage "ack needs at least one roster row name."
    ;;
  verdict)
    # One name at most: `verdict a b` is likelier a mistyped `ack a b`.
    [ $# -le 1 ] || usage "verdict takes at most one roster row name; got $#."
    VERDICT_NAME="${1:-}"
    ;;
  *) usage "unknown verb: $VERB" ;;
esac

# Fails open: a reporting verb must not die with what it reports on.
BIONIC_LIB_WANT="roots.sh root.sh roster.sh session.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_open "session-sweeper"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/roots.sh"
. "$BIONIC_LIB/root.sh"
# roster_open_names is the one close predicate, asked for the `acked=` column.
# shellcheck source=/dev/null
. "$BIONIC_LIB/roster.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# A verdict read without the clock, the field reader or the prose parser would be a guess.
bionic_need time.sh _time_epoch && bionic_need fields.sh line_field_v && bionic_need observe.sh parse_seconds \
  || { BIONIC_LIB_MISSING="time.sh, fields.sh or observe.sh"; loader_fail_open "session-sweeper"; }

# The session key from the one reader, so it is the key the roster's writers used.
SESSION_ID=$(session_id "" 2>/dev/null) || SESSION_ID=""
if [ -z "$SESSION_ID" ]; then
  die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
  die "Both verbs answer for ONE session's roster, so without the key there is nothing to"
  die "read and nothing to ledger. Run this from inside a Claude Code session."
  exit 3
fi

REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2

# A deliverable led by `record/` resolves against the docs root (lib/roots.sh docs_root). The
# project root is the tree this ran from, whose roster it answers for.
PROJECT_DIR="$REPO_REAL"
DOCS_ROOT="$(docs_root "$PROJECT_DIR")"

BIONIC_DIR="$REPO_REAL/.bionic"
STATE_DIR="$BIONIC_DIR/tmp"
for _component in "$BIONIC_DIR" "$STATE_DIR"; do
  if [ -L "$_component" ]; then
    die "REFUSED — $_component is a symbolic link."
    die "The state directory must be a real directory inside the repo. Remove the link"
    die "and re-run; nothing was written."
    exit 2
  fi
done

ROSTER_FILE="$STATE_DIR/${ROSTER_PREFIX}${SESSION_ID}${ROSTER_SUFFIX}"
LEDGER_FILE="$STATE_DIR/sweeper-${SESSION_ID}.state"

if [ -L "$LEDGER_FILE" ]; then
  die "REFUSED — $LEDGER_FILE is a symbolic link; nothing was written through it."
  die "Remove it and re-run."
  exit 2
fi

# file_mtime prints nothing for a path it cannot stat: a reader that needs a number writes `|| echo 0`.

# Existence only: `pgrep -f` on the full command line, with a `ps` fallback.
claims_live() {  # <pattern>
  local pat="$1"
  if command -v pgrep >/dev/null 2>&1; then
    pgrep -f -- "$pat" >/dev/null 2>&1
    return $?
  fi
  ps -eo command 2>/dev/null | grep -qF -- "$pat"
}

# The machine's clock, never a suite's pinned one.
now_epoch() { date -u +%s; }

# Folds `|` and control characters to a space, cut at 400. The body is hooks/session-poker.sh's
# `clean`, whose second argument this file never passes.
clean() {  # <value>
  local out="${1//[[:cntrl:]|]/ }"
  while :; do case "$out" in *"  "*) out="${out//  / }" ;; *) break ;; esac; done
  out="${out# }"; out="${out% }"
  case "${2:-}" in
    re_executes)
      out="${out//\%7C/|}"
      printf '%s' "${out//\%25/%}" ;;
    *)
      case " $ROSTER_LIST_FIELDS " in
        *" ${2:-} "*) printf '%s' "$out" ;;
        *) printf '%s' "${out:0:400}" ;;
      esac ;;
  esac
}

# Absolute stands; `record/…` is docs-root-relative; else project-relative. A `..` is the caller's.
abs_path() {  # <path, as the roster spells it> -> absolute
  case "$1" in
    /*)       printf '%s\n' "$1" ;;
    record/*) printf '%s/%s\n' "$DOCS_ROOT" "$1" ;;
    *)        printf '%s/%s\n' "$PROJECT_DIR" "$1" ;;
  esac
}

ledger_write() {  # <line> — append-only; the header is written once
  if [ ! -e "$LEDGER_FILE" ]; then
    printf '# bionic session sweeper ledger — schema %s — machine-local, safe to delete\n' \
      "$LEDGER_SCHEMA" >> "$LEDGER_FILE" 2>/dev/null && chmod 600 "$LEDGER_FILE" 2>/dev/null
  fi
  printf '%s\n' "$1" >> "$LEDGER_FILE" 2>/dev/null
}

# `grep -c` prints 0 and exits 1, so a `|| printf 0` fallback would answer two lines; only an all-digits
# answer is believed.
ledger_count() {  # <pattern> -> a single integer, on stdout
  local n
  n="$(grep -c -- "$1" "$LEDGER_FILE" 2>/dev/null)"
  case "$n" in
    ''|*[!0-9]*) n=0 ;;
  esac
  printf '%s' "$n"
}

# ACKED_NAMES: every name ever acked. ACKED_OPEN: roster_open_names. Acked means in the first and
# not the second.
ACKED_NAMES=""; ACKED_COUNT=0; ACKED_OPEN=""; ACKED_READ=0
read_acked() {
  ACKED_NAMES=""; ACKED_COUNT=0; ACKED_OPEN=""; ACKED_READ=1
  [ -f "$LEDGER_FILE" ] || return 0
  [ -L "$ROSTER_FILE" ] || ACKED_OPEN="$(roster_open_names "$ROSTER_FILE" "$LEDGER_FILE" "$SESSION_ID")"
  local line ev n
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "$LEDGER_SCHEMA|"*) : ;; *) continue ;; esac
    ev="$(line_field "$line" event)"
    [ "$ev" = "ack" ] || continue
    n="$(line_field "$line" name)"
    # An empty name would read as closing the whole roster, so it is dropped.
    [ -n "$n" ] || continue
    [ -n "$ACKED_NAMES" ] && grep -qxF -- "$n" <<< "$ACKED_NAMES" && continue
    ACKED_NAMES="${ACKED_NAMES}${n}
"
    ACKED_COUNT=$((ACKED_COUNT + 1))
  done < "$LEDGER_FILE"
}

ack_stamp_of() {  # <name> -> "<at> <by> <reason>" of its latest well-formed ack
  [ -f "$LEDGER_FILE" ] && [ ! -L "$LEDGER_FILE" ] || return 0
  SWEEP_ACK_NAME="$1" awk -F'|' '
    index($0, "sweeper-ledger/v1|") == 1 {
      ev = ""; nm = ""; at = ""; by = ""; rs = ""
      for (i = 2; i <= NF; i++) {
        k = substr($i, 1, index($i, "=") - 1); v = substr($i, index($i, "=") + 1)
        if (k == "event") ev = v; else if (k == "name") nm = v; else if (k == "at") at = v
        else if (k == "by") by = v; else if (k == "reason") rs = v
      }
      if (ev == "ack" && nm == ENVIRON["SWEEP_ACK_NAME"] && at != "" && at "" >= best "") {
        best = at; line = at " " by " " rs
      }
    }
    END { if (line != "") print line }' < "$LEDGER_FILE" 2>/dev/null
}

# Whole-line match, never a substring: `w4-s1` must not be closed by an ack of `w4-s10`. An ack
# older than the row's latest launch closes nothing.
row_acked() {  # <row name>
  # `<<<` appends a newline, and `grep -qxF -- ""` would match the empty line it makes.
  [ -n "$ACKED_NAMES" ] || return 1
  [ -n "$1" ] || return 1
  grep -qxF -- "$1" <<< "$ACKED_NAMES" || return 1
  [ -n "$ACKED_OPEN" ] || return 0
  ! grep -qxF -- "$1" <<< "$ACKED_OPEN"
}

# Every name the roster declares, for the ack's unknown-name warning; a symlinked roster is not read.
roster_names() {
  [ -L "$ROSTER_FILE" ] && return 0
  [ -f "$ROSTER_FILE" ] || return 0
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "roster-state/${ROSTER_VERSION}|"*) : ;; *) continue ;; esac
    line_field "$line" name
  done < "$ROSTER_FILE"
}

# The verdict writes nothing; its caller owns every consequence. Its exit code is the state's alone.
# landing_conjunct names the conjunct of one path (delivered=, missing=, empty=, stale=, symlink=,
# refused=). A directory walk is bounded, since a brief can name any directory.
LANDING_DIR_MAXDEPTH=8
LANDING_DIR_SCAN_CAP=200

CONJUNCT=""
landing_conjunct() {  # <path, as the roster spells it> <launched epoch|""> <launched ISO>
  local raw="$1" le="$2" liso="$3" p mtime newest f count=0 capped=0
  CONJUNCT=""
  # A `..` component is refused, not normalized: normalizing would hide which root the brief meant.
  if grep -qE '(^|/)\.\.(/|$)' <<< "$raw"; then
    CONJUNCT="refused=$raw (a deliverable path may not climb out of the project with '..' — name it as record/<file>, a project-relative path, or an absolute one)"
    return 1
  fi
  p="$(abs_path "$raw")"
  # A symbolic link is not a delivered artifact, on both branches.
  if [ -L "$p" ]; then
    CONJUNCT="symlink=$raw (a symbolic link is not a delivered artifact — write a real file)"
    return 1
  fi
  if [ -d "$p" ]; then
    # A directory is delivered when a file lives in it, dated by its newest file: `[ -s ]` is
    # true for an empty directory.
    newest=0
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      count=$((count + 1))
      mtime="$(file_mtime "$f" || echo 0)"
      case "$mtime" in ''|*[!0-9]*) mtime=0 ;; esac
      [ "$mtime" -gt "$newest" ] && newest="$mtime"
    done < <(find "$p" -maxdepth "$LANDING_DIR_MAXDEPTH" -type f 2>/dev/null \
             | head -n "$LANDING_DIR_SCAN_CAP")
    if [ "$count" -eq 0 ]; then
      CONJUNCT="empty=$raw"; return 1
    fi
    [ "$count" -ge "$LANDING_DIR_SCAN_CAP" ] && capped=1
    mtime="$newest"
  elif [ -e "$p" ]; then
    if [ ! -s "$p" ]; then
      CONJUNCT="empty=$raw"; return 1
    fi
    mtime="$(file_mtime "$p" || echo 0)"
  else
    CONJUNCT="missing=$raw"; return 1
  fi
  # A capped walk cannot date the delivery, so staleness is not judged.
  if [ "$capped" -eq 1 ]; then
    CONJUNCT="delivered=$raw (directory scan capped at $LANDING_DIR_SCAN_CAP files: not judged for staleness)"
    return 0
  fi
  # An unreadable launched_at drops the staleness conjunct; the caller says so.
  if [ -n "$le" ] && [ "$mtime" -le "$le" ]; then
    CONJUNCT="stale=$raw (mtime $(epoch_iso "$mtime") < launched_at $liso)"
    return 1
  fi
  CONJUNCT="delivered=$raw"
  return 0
}

# STILL-LIVE: a claimed process that exists, or a progress artifact written inside its declared
# cadence. A dead claim falls through to the progress check.
LIVE_REASON=""
row_still_live() {  # <claims> <progress> <cadence> <launched_at> <roster row>
  local claims="$1" prog="$2" cadence="$3" launched="$4" cad_s age mtime le p
  LIVE_REASON=""
  if [ -n "$claims" ] && claims_live "$claims"; then
    LIVE_REASON="claimed process pattern \"$claims\" matches a live process"
    return 0
  fi
  [ -n "$prog" ] || return 1
  cad_s="$(parse_seconds "$cadence")" || return 1
  p="$(abs_path "$prog")"
  if [ -e "$p" ]; then
    mtime="$(file_mtime "$p" || echo 0)"
    age=$(( $(now_epoch) - mtime ))
  else
    # Never written: dated from the launch.
    le="$(iso_epoch "$launched")"
    [ -n "$le" ] || return 1
    age=$(( $(now_epoch) - le ))
  fi
  [ "$age" -le "$cad_s" ] || return 1
  row_turn_ended "$5" && return 1
  LIVE_REASON="progress artifact $prog last changed ${age}s ago, inside the declared cadence \"$cadence\" (${cad_s}s)"
  return 0
}

# Notes are no life once the turn ended: the landing arm names its agent, or a turn-end line follows the launch.
TURN_ENDS_READ=""; TURN_ENDS=""
row_turn_ended() {
  local id="" name=""
  line_field_v id "$1" agent_id; line_field_v name "$1" name
  [ -n "$id" ] && [ "$id" = "${BIONIC_ENDED_ID:-}" ] && return 0
  [ -n "$TURN_ENDS_READ" ] || { TURN_ENDS="$(roster_turn_ends "$ROSTER_FILE")"; TURN_ENDS_READ=1; }
  case $'\n'"$TURN_ENDS" in *$'\n'"$name"$'\t'*) return 0 ;; esac
  return 1
}

# FOLLOW-UP: in the orchestrator's transcript, a name's latest SendMessage comes after its latest
# reply envelope (an idle notice is none). No transcript or jq is no follow-up. Read once, at MET.
FOLLOWUP_READ=0; FOLLOWUP_OPEN=""

# The transcript of one session id, scanned for under transcripts_dir; a symlink is not read.
transcript_of() {  # <session id> -> path on stdout, empty when there is none
  local d
  [ -n "$1" ] || return 0
  for d in "$(transcripts_dir)"/*/; do
    if [ -f "${d}$1.jsonl" ] && [ ! -L "${d}$1.jsonl" ]; then
      printf '%s' "${d}$1.jsonl"; return 0
    fi
  done
}

# Records in order, TAB-separated: `S <to> <ts>` a send, `R <name> <ts> <body>` a reply, `N <id> <ts>`
# a completed task-notification. A reply sent while the session is in its turn waits in the queue, and the session's
# record of it is the queued one: it is the reply from then, and its later delivery is the same reply, not a second.
# A queued record is read only when it opens with an agent's envelope, and only as that agent's reply: the person's own
# words, and the notifications, are queued the same way.
transcript_events() {  # <transcript>
  grep -F -e '"name":"SendMessage"' -e '<teammate-message' -e '<agent-message' -e '<task-notification' "$1" 2>/dev/null \
    | jq -R -r '
        # Every envelope in a text, as [name, body]; the body runs to its closing tag, or to
        # the end of the text when a truncated record has none.
        def replies:
          [scan("<(?:teammate-message teammate_id|agent-message from)=\"([^\"]+)\"[^>]*>((?:(?!</(?:teammate-message|agent-message)>)[\\s\\S])*)")]
          | .[]
          | select((.[1] | (fromjson? // null) | type == "object" and .type == "idle_notification") | not)
          | ["R", .[0], (.[1] | gsub("[\t\r\n]+"; " "))];
        def notes:
          [scan("<task-notification>((?:(?!</task-notification>)[\\s\\S])*)")]
          | .[] | .[0]
          | select(test("<status>completed</status>"))
          | ([scan("<(?:task-id|tool-use-id)>([^<]+)</")] | .[] | ["N", .[0], ""]);
        def said: (replies, notes);
        (fromjson? // empty)
        | select(type == "object" and .isSidechain != true)
        | (.timestamp // "") as $ts
        | if .type == "assistant" then
            (.message.content // [] | if type == "array" then .[] else empty end
             | select(type == "object" and .type == "tool_use" and .name == "SendMessage")
             | "S\t\(.input.to // "" | tostring)\t\($ts)")
          elif .type == "user" then
            (.message.content
             | if type == "string" then .
               elif type == "array" then ([.[] | select(type == "object" and .type == "text") | .text] | join("\n"))
               else "" end
             | said | "\(.[0])\t\(.[1])\t\($ts)\t\(.[2])")
          elif .type == "attachment" then
            (.attachment
             | select(type == "object" and .type == "queued_command")
             | .prompt | select(type == "string")
             | said | "\(.[0])\t\(.[1])\t\($ts)\t\(.[2])")
          elif .type == "queue-operation" and .operation == "enqueue" then
            (.content | select(type == "string")
             | select(test("^\\s*<(?:teammate-message teammate_id|agent-message from)=\""))
             | replies | "\(.[0])\t\(.[1])\t\($ts)\t\(.[2])\tqueued")
          else empty end' 2>/dev/null \
    | awk -F'\t' -v OFS='\t' '
        $1 == "R" && $5 == "queued" { q[$2 FS $4]++; print $1, $2, $3, $4; next }
        $1 == "R" && q[$2 FS $4] > 0 { q[$2 FS $4]--; next }
        { print }'
}

# This session's events, read once a process; EVENTS_OWN_FOUND says a transcript was there.
EVENTS_OWN_READ=0; EVENTS_OWN=""; EVENTS_OWN_FOUND=0
read_own_events() {
  local tr
  EVENTS_OWN_READ=1; EVENTS_OWN=""; EVENTS_OWN_FOUND=0
  command -v jq >/dev/null 2>&1 || return 0
  tr="$(transcript_of "$SESSION_ID")"
  [ -n "$tr" ] || return 0
  EVENTS_OWN_FOUND=1
  EVENTS_OWN="$(transcript_events "$tr")"
}

read_followups() {
  FOLLOWUP_READ=1; FOLLOWUP_OPEN=""
  [ "$EVENTS_OWN_READ" = 1 ] || read_own_events
  [ -n "$EVENTS_OWN" ] || return 0
  FOLLOWUP_OPEN="$(printf '%s\n' "$EVENTS_OWN" \
    | awk -F'\t' '
        { n = $2; sub(/ \[[^]]*\]$/, "", n); sub(/@.*$/, "", n); if (n == "") next
          if ($1 == "S") { sent[n] = NR; at[n] = $3 } else if ($1 == "R") { rep[n] = NR } }
        END { for (n in sent) if (!(n in rep) || sent[n] > rep[n]) printf "%s\t%s\n", n, at[n] }')"
  return 0
}

# A MET row with a follow-up in flight becomes FOLLOW-UP; one the ack closed stays MET, the send named.
verdict_followup() {  # <roster row> — rewrites VERDICT_STATE/VERDICT_DETAIL when it applies
  local name tid n at stamp s_at s_by s_why
  [ "$FOLLOWUP_READ" = 1 ] || read_followups
  [ -n "$FOLLOWUP_OPEN" ] || return 0
  name="$(line_field "$1" name)"
  tid="$(line_field "$1" teammate_id)"; tid="${tid%%@*}"
  while IFS=$'\t' read -r n at; do
    [ -n "$n" ] || continue
    if [ "$n" = "$name" ] || { [ -n "$tid" ] && [ "$n" = "$tid" ]; }; then
      [ "$ACKED_READ" = 1 ] || read_acked
      if row_acked "$(clean "$name")"; then
        stamp="$(ack_stamp_of "$(clean "$name")")"
        read -r s_at s_by s_why <<< "$stamp"
        VERDICT_DETAIL="follow-up ignored: row acked at ${s_at:-an unreadable time}${s_by:+ (by $s_by${s_why:+, reason $s_why})} — the close stands, and a send after it reopens nothing${at:+ (sent $at)}. The contract itself is met: $VERDICT_DETAIL"
        return 0
      fi
      VERDICT_STATE="FOLLOW-UP"
      VERDICT_DETAIL="follow-up in flight — a message was sent to this agent${at:+ at $at} and it has not answered since; nothing lands or stands down until it does. The contract itself is met: $VERDICT_DETAIL"
      return 0
    fi
  done <<EOF
$FOLLOWUP_OPEN
EOF
  return 0
}

# The completion signal, after `launched_at`: a reply naming a deliverable (any reply when none is
# declared), a completed task-notification of `agent_id=` or `tool_use_id=`, or the `done=` marker.
# With no transcript and no marker it is not judged (exit 2).
SAID=""
row_said() {  # <roster row> <launched epoch|""> <launched ISO> -> 0 said, 1 not, 2 not judged
  local row="$1" le="$2" liso="$3" dm p mtime afrom tr ev="" have=0 hit
  SAID=""
  dm="$(line_field "$row" done)"
  if [ -n "$dm" ]; then
    have=1
    p="$(abs_path "$dm")"
    if [ -f "$p" ] && [ ! -L "$p" ]; then
      mtime="$(file_mtime "$p" || echo 0)"
      case "$mtime" in ''|*[!0-9]*) mtime=0 ;; esac
      if [ -z "$le" ] || [ "$mtime" -gt "$le" ]; then
        SAID="said=done marker $dm"; return 0
      fi
    fi
  fi
  [ "$EVENTS_OWN_READ" = 1 ] || read_own_events
  if [ "$EVENTS_OWN_FOUND" = 1 ]; then have=1; ev="$EVENTS_OWN"; fi
  afrom="$(line_field "$row" adopted_from)"
  if [ -n "$afrom" ] && [ "$afrom" != "$SESSION_ID" ] && command -v jq >/dev/null 2>&1; then
    tr="$(transcript_of "$afrom")"
    if [ -n "$tr" ]; then have=1; ev="${ev}${ev:+$'\n'}$(transcript_events "$tr")"; fi
  fi
  [ "$have" = 1 ] || return 2
  hit="$(printf '%s\n' "$ev" | SAID_NAME="$(line_field "$row" name)" \
      SAID_TID="$(line_field "$row" teammate_id)" SAID_AID="$(line_field "$row" agent_id)" \
      SAID_TUID="$(line_field "$row" tool_use_id)" SAID_AT="${le:+${liso:0:19}}" \
      SAID_DELIV="$(line_field "$row" deliverable)" awk -F'\t' '
    BEGIN { n = ENVIRON["SAID_NAME"]; t = ENVIRON["SAID_TID"]; sub(/@.*$/, "", t)
            a = ENVIRON["SAID_AID"]; u = ENVIRON["SAID_TUID"]; l = ENVIRON["SAID_AT"]
            nd = 0; m = split(ENVIRON["SAID_DELIV"], dl, ",")
            for (i = 1; i <= m; i++) {
              p = dl[i]; sub(/^ +/, "", p); sub(/ +$/, "", p); if (p == "") continue
              b = p; sub(/^.*\//, "", b); nd++; dp[nd] = p; db[nd] = b
            } }
    function names(s,   i) {
      if (nd == 0) return 1
      for (i = 1; i <= nd; i++) if (index(s, dp[i]) || (db[i] != "" && index(s, db[i]))) return 1
      return 0
    }
    {
      k = ""
      if ($1 == "R") { r = $2; sub(/@.*$/, "", r)
                       if (r != "" && (r == n || (t != "" && r == t)) && names($4)) k = "message" }
      else if ($1 == "N" && $2 != "" && ($2 == a || $2 == u)) k = "task-notification"
      if (k != "" && (l == "" || substr($3, 1, 19) >= l)) { print k " at " $3; exit }
    }')"
  if [ -n "$hit" ]; then SAID="said=$hit"; return 0; fi
  return 1
}

# One row in, one state out, in the header's precedence. A waiver beside a declared deliverable is
# disregarded and said. A row declaring nothing is MET vacuously. VERDICT_CAUSE is `unsaid` when
# only the completion signal is missing, else `missing`.
VERDICT_STATE=""; VERDICT_DETAIL=""; VERDICT_CAUSE=""
verdict_row() {  # <roster row>
  local row="$1" launched deliv waiver source claims prog cadence le p n=0 fails="" oks="" old
  local note="" restarted rnote="" sig=""
  waiver="$(line_field "$row" waiver)"
  source="$(line_field "$row" source)"
  launched="$(line_field "$row" launched_at)"
  deliv="$(line_field "$row" deliverable)"
  claims="$(line_field "$row" claims)"
  prog="$(line_field "$row" progress)"
  cadence="$(line_field "$row" cadence)"
  VERDICT_STATE=""; VERDICT_DETAIL=""; VERDICT_CAUSE="missing"

  if [ -n "$waiver" ]; then
    # `source=` is the writer's word; anything but `inferred` reads as declared.
    if [ -n "$deliv" ] && [ "$source" != "inferred" ]; then
      note="waiver disregarded — the brief declared an artifact AND waived it, which cannot both hold: $waiver"
    else
      VERDICT_STATE="WAIVED"
      VERDICT_DETAIL="the brief waived this contract: $waiver"
      return 0
    fi
  fi

  # A restart after an ack is named, never judged against: it holds a slot again, and the
  # deliverable is still dated against the contract's launch.
  restarted="$(line_field "$row" restarted_at)"
  [ -z "$restarted" ] || rnote="restarted at $restarted after the ack of this name — it holds a slot again, and the contract is judged against its launch at ${launched:-an unreadable time}"
  le="$(iso_epoch "$launched")"
  # Every declared path is judged, so the readback names every failing conjunct.
  old="$IFS"; IFS=','; set -f
  # shellcheck disable=SC2086
  set -- $deliv
  set +f; IFS="$old"
  for p in "$@"; do
    p="${p#"${p%%[! ]*}"}"; p="${p%"${p##*[! ]}"}"
    [ -n "$p" ] || continue
    n=$((n + 1))
    if landing_conjunct "$p" "$le" "$launched"; then
      oks="${oks}${oks:+; }${CONJUNCT}"
    else
      fails="${fails}${fails:+; }${CONJUNCT}"
    fi
  done

  # The signal is asked only of a row whose deliverables all landed.
  if [ -z "$fails" ]; then
    row_said "$row" "$le" "$launched"
    case $? in
      0) sig="$SAID" ;;
      1) VERDICT_CAUSE="unsaid"
         fails="unsaid=$(line_field "$row" name) (no message naming the deliverable, completed task-notification or Done marker after launched_at ${launched:-unreadable})${oks:+ — landed: $oks}" ;;
      *) sig="completion signal not judged (no transcript to read, no Done marker declared)" ;;
    esac
  fi

  if [ "$n" -eq 0 ] && [ -z "$fails" ]; then
    VERDICT_STATE="MET"
    VERDICT_DETAIL="${note:+$note; }no deliverable declared — this row names nothing to hold it to; $sig${rnote:+; $rnote}"
    verdict_followup "$row"
    return 0
  fi
  if [ -z "$fails" ]; then
    oks="$oks; $sig"
    VERDICT_STATE="MET"; VERDICT_DETAIL="${note:+$note; }$oks"
    [ -n "$le" ] || VERDICT_DETAIL="${note:+$note; }$oks (launched_at \"$launched\" unreadable: not judged for staleness)"
    VERDICT_DETAIL="$VERDICT_DETAIL${rnote:+; $rnote}"
    verdict_followup "$row"
    return 0
  fi
  if row_still_live "$claims" "$prog" "$cadence" "$launched" "$row"; then
    VERDICT_STATE="STILL-LIVE"
    VERDICT_DETAIL="${note:+$note; }$LIVE_REASON; outstanding: $fails${rnote:+; $rnote}"
    return 0
  fi
  VERDICT_STATE="UNMET"; VERDICT_DETAIL="${note:+$note; }$fails"
  [ -n "$le" ] || VERDICT_DETAIL="${note:+$note; }$fails (launched_at \"$launched\" unreadable: not judged for staleness)"
  VERDICT_DETAIL="$VERDICT_DETAIL${rnote:+; $rnote}"
  return 0
}

# One line per name, `<name> TAB <contracts> TAB <latest row>`: every writer copies the contract
# forward, so the latest row holds it. Contracts are distinct non-empty tool_use_ids. A refused dispatch
# is no agent: pass one finds its id, two skips it.
latest_rows() {
  [ -f "$ROSTER_FILE" ] || return 0
  awk -v pfx="roster-state/${ROSTER_VERSION}|" -v sid="$SESSION_ID" '
    index($0, pfx) != 1 { next }
    {
      name = ""; rsession = ""; tuid = ""; refused = index($0, "|status=refused|") > 0
      nf = split($0, f, "|")
      for (i = 1; i <= nf; i++) {
        # The first field of a key wins, so a forged later name= cannot overrule the writer.
        if (name == "" && substr(f[i], 1, 5) == "name=") name = substr(f[i], 6)
        if (rsession == "" && substr(f[i], 1, 8) == "session=") rsession = substr(f[i], 9)
        if (tuid == "" && substr(f[i], 1, 12) == "tool_use_id=") tuid = substr(f[i], 13)
      }
      # A row of another session only appears in a hand-edited or copied file.
      if (rsession != "" && rsession != sid) next
      if (FNR == NR) { if (refused && tuid != "") cancelled[tuid] = 1; next }
      if (refused || (tuid != "" && (tuid in cancelled))) next
      if (name == "") name = "(unnamed)"
      gsub(/\t/, " ", name)
      if (tuid != "" && !((name SUBSEP tuid) in seen)) {
        seen[name SUBSEP tuid] = 1
        contracts[name]++
      }
      if (!(name in row)) { order[++n] = name }
      row[name] = $0
    }
    END {
      for (i = 1; i <= n; i++)
        printf "%s\t%d\t%s\n", order[i], contracts[order[i]] + 0, row[order[i]]
    }
  ' "$ROSTER_FILE" "$ROSTER_FILE" 2>/dev/null
}

# The latest row for one name, or empty, for the ack verb's UNMET warning.
row_for_name() {  # <name>
  local _want="$1" _row _rname _nc
  # `$'\t'`: an IFS prefix's command substitution would run every iteration.
  while IFS=$'\t' read -r _rname _nc _row; do
    [ -n "$_row" ] || continue
    [ "$_rname" = "$_want" ] && { printf '%s\n' "$_row"; return 0; }
  done <<EOF
$(latest_rows)
EOF
}

case "$VERB" in

  verdict)
    # A symlinked roster is refused here, where `ack` only warns.
    if [ -L "$ROSTER_FILE" ]; then
      die "REFUSED — $ROSTER_FILE is a symbolic link; the roster was not read."
      die "A verdict over a roster this script cannot trust would be a claim about contracts"
      die "it never saw. Remove the link and re-run; nothing was written."
      exit 2
    fi

    _want="$(clean "$VERDICT_NAME")"
    # The ledger is read once, ahead of the loop.
    read_acked
    _rows="$(latest_rows)"
    _n=0; _met=0; _unmet=0; _waived=0; _live=0; _ambig=0; _follow=0; _unmet_lines=""; _unsaid=0
    while IFS=$'\t' read -r _rname _ncontracts _row; do
      [ -n "$_row" ] || continue
      [ -z "$_want" ] || [ "$_rname" = "$_want" ] || continue
      verdict_row "$_row"
      # One name, two contracts: no reader can tell which one is stopping, so none is judged. A
      # waiver is answered first.
      if [ "$VERDICT_STATE" != "WAIVED" ] && [ "${_ncontracts:-0}" -gt 1 ]; then
        VERDICT_STATE="AMBIGUOUS"
        VERDICT_DETAIL="$_ncontracts contracts share the name \"$_rname\" on this roster; no reader can tell which one is stopping, so none of them is judged. Re-dispatch under distinct names, or read the rows by tool_use_id."
      fi
      _n=$((_n + 1))
      # Asked with the cleaned name the ledger stores.
      _pname="$(clean "$_rname")"
      _acked=no; row_acked "$_pname" && _acked=yes
      printf '%s|at=%s|session=%s|name=%s|state=%s|acked=%s|detail=%s\n' \
        "$VERDICT_SCHEMA" "$(iso_now)" "$SESSION_ID" "$_pname" \
        "$VERDICT_STATE" "$_acked" "$(clean "$VERDICT_DETAIL")"
      case "$VERDICT_STATE" in
        MET)        _met=$((_met + 1)) ;;
        WAIVED)     _waived=$((_waived + 1)) ;;
        STILL-LIVE) _live=$((_live + 1)) ;;
        AMBIGUOUS)  _ambig=$((_ambig + 1)) ;;
        FOLLOW-UP)  _follow=$((_follow + 1)) ;;
        UNMET)
          _unmet=$((_unmet + 1))
          [ "$VERDICT_CAUSE" = unsaid ] && _unsaid=$((_unsaid + 1))
          _unmet_lines="${_unmet_lines}UNMET — ${_rname}: $(clean "$VERDICT_DETAIL")
"
          ;;
      esac
    done <<EOF
$_rows
EOF

    # Nothing to answer for is not a failure: no row of a name, or no roster yet, exits 0.
    if [ "$_n" -eq 0 ]; then
      if [ -n "$_want" ]; then
        say "no row named \"$_want\" on this session's roster; there is no contract to hold"
      else
        say "no contract rows on this session's roster"
      fi
      exit 0
    fi

    say "$_n row(s): $_met MET, $_unmet UNMET, $_waived WAIVED, $_live STILL-LIVE, $_ambig AMBIGUOUS, $_follow FOLLOW-UP"
    if [ "$_unmet" -gt 0 ]; then
      printf '%s' "$_unmet_lines" | while IFS= read -r _l; do
        [ -n "$_l" ] && say "$_l"
      done
      [ "$_unsaid" -lt "$_unmet" ] && say "the named artifacts are not on disk as the brief declared them."
      [ "$_unsaid" -gt 0 ] && say "the artifacts landed, but no message naming them, completed task-notification or Done marker followed the launch — the agent gives one by sending its report, naming its artifact, with SendMessage, or by writing the Done marker its brief names."
      say "Nothing was stopped, judged, or recorded — this verb only reads."
      exit 1
    fi
    exit 0
    ;;

  ack)
    mkdir -p "$STATE_DIR" 2>/dev/null
    if [ ! -d "$STATE_DIR" ]; then
      die "REFUSED — the state directory could not be created ($STATE_DIR)."
      exit 2
    fi

    _known="$(roster_names)"
    # This process's own lines only; the trailing `|` keeps pid 123 from matching 1234.
    _before="$(ledger_count "|event=ack|.*|pid=$$|")"
    _recorded=""; _unknown=""
    _ack_attr="|by=${ACK_BY}"
    [ -n "$ACK_REASON" ] && _ack_attr="${_ack_attr}|reason=${ACK_REASON}"
    for _name in "${ACK_NAMES[@]}"; do
      _name="$(clean "$_name")"
      [ -n "$_name" ] || continue
      grep -qxF -- "$_name" <<< "$_known" \
        || _unknown="${_unknown}${_unknown:+, }${_name}"

      # An ack over an UNMET row closes it and warns, by verdict_row's answer.
      _ack_suffix=""
      _ack_row="$(row_for_name "$_name")"
      if [ -n "$_ack_row" ]; then
        verdict_row "$_ack_row"
        if [ "$VERDICT_STATE" = "UNMET" ]; then
          say "WARNING: acking UNMET contract — $(clean "$VERDICT_DETAIL")"
          _ack_suffix="|verdict=UNMET|detail=$(clean "$VERDICT_DETAIL")"
        fi
      fi
      # name= stays where readers find it, and detail=, the one field holding a sentence, stays last.
      ledger_write "${LEDGER_SCHEMA}|event=ack|at=$(iso_now)|epoch=$(now_epoch)|pid=$$|session=${SESSION_ID}|name=${_name}${_ack_attr}${_ack_suffix}"
      _recorded="${_recorded}${_recorded:+, }${_name}"
    done
    [ -n "$_recorded" ] || usage "ack needs at least one non-empty row name."

    _after="$(ledger_count "|event=ack|.*|pid=$$|")"
    if [ "$_after" -le "$_before" ]; then
      die "REFUSED — the ack could not be journalled to $LEDGER_FILE."
      die "An unrecorded ack leaves the row open to every later reader, so the failure is"
      die "reported rather than assumed away."
      exit 2
    fi

    read_acked
    say "acked: $_recorded"
    # An unknown name is recorded and warned about, never refused: an ack can precede its row.
    if [ -n "$_unknown" ]; then
      say "no roster row carries: $_unknown — recorded anyway; each closes a row of that name"
      say "launched before this ack, never one launched after it. Check the spelling against: $LEDGER_FILE"
    fi
    say "$ACKED_COUNT row(s) acked for this session; an acked row is closed for every reader"
    exit 0
    ;;
esac
