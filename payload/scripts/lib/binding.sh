# payload/scripts/lib/binding.sh — THE ONE WRITER OF THE SESSION MARKER.
#
# WHAT IT OWNS (wave-session-bound-run, 2026-09-04, spec §Design "Session binding";
# AC-7/AC-8/AC-9). Exactly one writer function, and it is the only code in this tree permitted to
# create or rewrite `<root>/.bionic/tmp/engaged-<sid>.state`:
#   bind_plan <root> <sid> <plan|none> -> 0 written · 1 refused-invalid · 2 write failure,
#                                          and BIND_REFUSAL naming WHICH of the five
#
# WHY A FILE OF ITS OWN, for one function. Three callers write this marker —
# `hooks/engage.sh` at invocation, `hooks/session-poker.sh bind` when the operator names a
# run, `hooks/canonical-sdlc-governing-skill.sh` when a run's plan file is first written —
# and before this wave the invariants lived inline in engage.sh, where the other two could
# not reach them. A marker is what points every wall in the fleet at a PARTICULAR plan, so
# three spellings of the write is three chances to produce a marker that reads wrong. The
# invariants are asserted once, here: the two-line shape, mode 600, the symlink refusal on
# the marker path AND its two directories, the CANONICAL spelling of the plan, and membership
# in `open_runs` at the instant of the write.
#
# IT REFUSES RATHER THAN GUESSES. A bound plan must be an absolute path that `open_runs`
# lists for THIS root, checked with both sides resolved. Not "a file that exists", not "a
# path under the docs root" — the same set membership `session_run` will later rule on, so
# a binding cannot be written that the reader would then have to reject. `none` is always
# accepted and never validated: it is what engagement writes when the root holds zero or
# several open runs, and it is the marker's way of saying "unbound", not a path.
#
# ENGAGED_AT IS PRESERVED, NEVER REFRESHED. The stamp answers "since when has this session
# been inside bionic", and a session engages once however many times it invokes the skill.
# It is minted only when the existing marker has no stamp to carry forward.
#
# FAIL DIRECTION. This is the write behind the one artifact whose PRESENCE opens walls, so
# every doubt resolves to NOT writing: a misshapen sid, a symlink anywhere on the marker's
# own path, a plan that is not an open run. Refusal is silent and returns 1; the caller
# decides what to say. A
# tree that cannot take the write is a different answer — 2 — because a refusal is the
# caller's fault and a broken tree is not.
#
# PRINTS NOTHING, EVER. Callers print; `bind_plan` reports by exit status and by
# `BIND_REFUSAL` alone, and `bind_holders` (below) by exit status and `BIND_HOLDERS`.
#
# ONE READER BESIDE THE WRITER (wave-23-fixit-1810 T13, critic C-3; spec D1 Δ4).
# `bind_holders` answers the one question engagement asks before it GUESSES a binding:
# which other sessions' markers already name this plan. It lives here, not in run.sh,
# because the answer is a plan compare and `_bind_resolve` is this file's: a marker stores
# the canonical spelling `bind_plan` wrote, and the candidate comes off `open_runs`' walk,
# so both sides go through the one resolver or a symlinked root reads as two plans.
# Liveness is NOT asked here — that is the sweeper's predicate (lib/patrol.sh), and this
# file depends on run.sh alone; the caller intersects.
#
# WHICH REFUSAL IS A VARIABLE, NOT A WIDER SET OF EXIT CODES (epic-23 wave-18-fixit-185,
# REQ-2 AC-2.2; A-T3.1). Five causes shared one status, so every caller that wanted to say
# why had to re-derive it from the filesystem afterwards — hooks/session-poker.sh:3203 does
# exactly that, in a comment calling the re-derivation "POSITIONAL", and the PostToolUse
# bind arm cannot re-derive anything: by the time it runs the tool has already written the
# file. The five names below are therefore set on the way out, beside the status rather
# than inside it. WIDENING THE STATUS WAS THE FIRST DESIGN AND IT INVERTS TWO READERS
# OUTSIDE THIS FILE: tests/engage.test.sh §E8 (f)(g)(g2)(h) pins `exit 1` for four of the
# five, and hooks/session-poker.sh:3199 reads `BIND_RC -ge 2` as "the marker write failed",
# so a sixth code would report a valid refusal as a broken tree. The status contract is
# unchanged and the distinction rides beside it. [WALL: tests/binding.test.sh]
#
#   BIND_REFUSAL — empty on success, and CLEARED ON ENTRY so a reader can never attribute
#   the previous call's decline to this one:
#
#     1 sid                 the sid is empty, `unknown`, or outside [A-Za-z0-9_-]
#     2 marker-dir-symlink  `.bionic` or `.bionic/tmp` on the marker's own path is a link
#     3 marker-symlink      the marker file itself is a link
#     4 unresolvable        the plan is not an absolute path whose directory resolves, or
#                           the open-run set could not be read
#     5 not-an-open-run     the plan resolves and is not a member of `open_runs "$root"`
#     6 write-failed        the write itself failed — status 2, a broken tree and not a
#                           refusal, which is why it is numbered with them and not among them
#     7 record-failed       the marker was written and the binding record beside the seal
#                           could not be (status 2; THE RECORD, below)
#
# THE RECORD BESIDE THE SEAL (the seal holds the binding). Every binding this function writes,
# `none` included, is also recorded in the seal's home (lib/seal.sh `seal_binding_put`), the
# one place lib/run.sh `session_plan` believes over the marker: the marker can be removed,
# linked or rewritten by any tool in the tree, the record cannot. A root in no repository has
# no home and keeps no record, and its marker answers as before. The record is written after
# the marker; one that cannot be written is taken away, so a stale record never outvotes the
# marker just written, and the call returns 2.
#
# THE RUN'S SESSIONS (wave-36 T9; spec D10, design ledger Δ3 "D5 1"; AC-4.2). A `/clear`
# re-keys the session, so a reader keyed by the live session id loses what the session before
# it did. The run owns its session history instead: the act that binds a plan appends one
# bind event to the run's log, `session=<sid> by=<act>` (act: engage | bind | write), through
# the type's one writer, lib/proof.sh `proof_bind_event`; the plan is never written.
#
# `bind_plan`'s fourth operand names the act (engage.sh, `session-poker.sh bind`, and the
# governing skill's bind on the Write that creates a plan). The event is appended once per
# session — a later binding by the same session appends none, so the log does not grow with
# every engagement — never for `none` and never when no act is named. `bind_sessions <plan>
# [<root>]` is its one reader. Neither the marker's status contract nor its shape changes:
# the record reports beside it, in `BIND_SESSION`:
#
#     recorded  the event was appended   present  the run already holds this session
#     act       the act is not one of the three, nothing written
#     failed    the run's log could not take the event (no record to hold it, or the writer
#               could not be loaded); the marker stands, and the session's next binding act
#               appends it
#
# DEPENDS ON run.sh, which must be sourced first: `engaged_marker_path` owns the sid shape
# rule and the marker path, `open_runs` owns the set, `_run_lines` owns the line-ending
# translation. Every consumer names both files in its `BIONIC_LIB_WANT` line.
#
# BASH 3.2. No associative arrays, no `${var^^}`, no `mapfile`.
#
# FUNCTIONS ONLY — sourcing this file runs one top-level command, the loader's bootstrap below, and prints nothing.
#
# [WALL: tests/engage.test.sh]
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# time.sh, THE SOFT SOURCE for the instant, the clock and the modified time: each has one reader there. A copy of
# this file read away from its directory finds no time.sh and still loads.
bionic_need time.sh _time_epoch || :

# _bind_resolve <abs-path> -> the path with its DIRECTORY resolved (symlinks and `..`
# collapsed by `pwd -P`) and its final component left alone; exit 1 on a relative path or a
# directory that does not resolve.
#
# THE FINAL COMPONENT IS DELIBERATELY NOT RESOLVED. Both sides of the membership compare go
# through this, and `open_runs` reports what `find` walked — so resolving the leaf here
# would make a plan reachable through a symlink compare unequal to itself. Resolving the
# directory is what makes `/a/./b/../plans/x.md` and `/a/plans/x.md` the same binding.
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

# bind_delivered <root> <resolved plan> -> 0 when the plan is one of the root's run candidates (the walk `open_runs`
# reads, lib/run.sh `_run_candidates`) whose run the reader's step calls delivered (`run_step`), never abandoned.
# 1 otherwise, silent.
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

# bind_plan <root> <sid> <plan|none> [<act>] -> write the session's binding; with an act and a
# plan, the session's bind event in that run's log too (THE RUN'S SESSIONS, above; never changes the status).
#
#   0  written: the marker is exactly `plan=<value>\nengaged_at=<iso>\n`, mode 600, and
#      <value> is the plan's CANONICAL spelling (`_bind_resolve`'s) or the literal `none`
#   1  refused: the sid is misshapen, the marker path or either of its two directories is a
#      symlink, or the plan is not an absolute path that `open_runs "$root"` lists (with the act
#      `bind`, or that `bind_delivered` admits)
#   2  the write itself failed (unwritable tree, a directory in the way, no clock)
#
# THE BIND VERB MAY NAME A DELIVERED RUN (wave-36 T14; D13, AC-7.7; ruling r1791955629-34788). With the act `bind`
# (session-poker.sh's verb, and only it), a delivered plan of this root is admitted too, and BIND_DELIVERED reads
# `yes`: the session then reads it `bound-closed`, which opens no plan verb; its cells are changed by an edit. Engagement
# (`engage`), the governing skill's Write (`write`) and an act-less call keep the open-run set, unchanged.
bind_plan() {
  local root="$1" sid="$2" plan="$3" act="${4:-}"
  local path
  # CLEARED FIRST, ABOVE EVERY ARM THAT COULD REFUSE.
  BIND_REFUSAL=""; BIND_SESSION=""; BIND_DELIVERED=""
  path=$(engaged_marker_path "$root" "$sid") || { BIND_REFUSAL="sid"; return 1; }

  # THE WHOLE MARKER PATH, NOT JUST ITS LEAF (S10a, review SEC F1). A leaf-only `-L` test
  # answers "is the marker a link" and leaves "is the marker's DIRECTORY a link" unasked, so
  # a tree shipping `.bionic/tmp` — or `.bionic` — as a symlink had this function create a
  # file outside the root while every check passed. Both ancestors are derived from `$path`
  # rather than rebuilt from `$root`, because `engaged_marker_path` owns that spelling and a
  # second copy of it here is a second place for the layout to drift.
  local mtmp mbio
  mtmp=$(dirname "$path")
  mbio=$(dirname "$mtmp")
  if [ -L "$mtmp" ] || [ -L "$mbio" ]; then BIND_REFUSAL="marker-dir-symlink"; return 1; fi

  # Refused BEFORE it is followed, and before anything is read out of it: a planted link
  # would otherwise have this function read a stamp out of, and then clobber, a file outside
  # the tree on the one write bionic performs at the invocation the user just typed. It is
  # tested AGAIN immediately before the write — see there for why once is not enough.
  [ -L "$path" ] && { BIND_REFUSAL="marker-symlink"; return 1; }

  # MEMBERSHIP, not existence. `open_runs` is the same set `session_run` rules on, so a
  # binding this accepts is one the reader will honour.
  #
  # `want` IS WHAT GETS STORED (S10a, review SEC "one correctness note"). This validated a
  # RESOLVED spelling and then wrote the RAW argument, so a caller passing
  # `<docs>/plans/../plans/p.md` — or reaching the root through a symlinked alias — left a
  # marker whose text does not share the docs-root prefix it was checked against. Nothing
  # compares on that prefix today; the point is that the next thing to try would be wrong,
  # and the one site that already compares two spellings (`adopt_plan_key`) has to normalize
  # at compare time to work around it. Storing the canonical spelling costs nothing.
  local value="$plan"
  if [ "$plan" != "none" ]; then
    local want found=0
    want=$(_bind_resolve "$plan") || { BIND_REFUSAL="unresolvable"; return 1; }
    # MEMBERSHIP IS ASKED OF THE ONE PLAN, NOT THE WHOLE TREE (REQ-2, AC-2.1). `run_open_member`
    # answers exactly what the old `open_runs` walk answered — is `want` an open run candidate of
    # this root — without reading and folding every other plan the root holds. The delivered arm
    # (`bind` only) still walks `_run_candidates`, since a delivered run is NOT in the open set and
    # only its presence as a candidate makes it this root's to bind.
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

  # ENGAGED_AT: carried forward from whatever is on disk, minted only when there is
  # nothing to carry. Read through `_run_lines` so a marker that went through a
  # CRLF-normalising tool does not bake a trailing CR into the value forever — every
  # consumer reads that stamp as text.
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

  # THE LEAF IS TESTED AGAIN, HERE, AND THAT IS THE ONE THAT MATTERS (S10a, review SEC F2).
  # Between the first `-L` above and this write sit `_bind_resolve`, the WHOLE `open_runs`
  # walk — seconds, not microseconds, at a few hundred open plans — and the `engaged_at`
  # read. A `>` redirect follows a link planted inside that window, and `umask`/`chmod`
  # govern the MODE of whatever the write lands on, not what it lands on. Re-testing
  # immediately before the redirect shrinks the window to the gap between two adjacent
  # commands, at the cost of one `test`. The earlier check is not redundant: it is what keeps
  # the `engaged_at` read above from following a link out of the tree in the first place.
  [ -L "$path" ] && { BIND_REFUSAL="marker-symlink"; return 1; }

  # `umask` is shell-global, so the write runs in a subshell rather than leaking a
  # tightened mask back to a hook that has other files to create. The explicit chmod is
  # NOT redundant with it: `>` onto an existing file keeps that file's mode, so a marker
  # first written under a looser umask would stay loose forever without this.
  ( umask 077; printf 'plan=%s\nengaged_at=%s\n' "$value" "$stamp" > "$path" ) 2>/dev/null \
    || { BIND_REFUSAL="write-failed"; return 2; }
  chmod 600 "$path" 2>/dev/null || :
  _bind_record "$root" "$sid" "$value" || { BIND_REFUSAL="record-failed"; return 2; }
  # THE RUN'S SESSIONS: after the marker, so a bind event never stands for a binding that was
  # not written. Its outcome rides in BIND_SESSION; the binding's status is the marker's.
  if [ -n "$act" ] && [ "$value" != "none" ]; then
    bind_record_session "$value" "$sid" "$act" || :
  fi
  return 0
}

# _bind_record <root> <sid> <canonical plan|none> -> 0 recorded beside the seal, or no home (or
# no seal library) to record in; 1 the record could not be written (and a record standing from before is removed,
# so the marker just written answers). lib/seal.sh is loaded, beside this file, the first time.
_bind_record() {
  local rc=0
  # No library to record with is no record for the reader to believe either: the marker answers.
  bionic_need seal.sh seal_binding_put || return 0
  seal_binding_put "$1" "$2" "$3" || rc=$?
  case "$rc" in
    0|2) return 0 ;;
  esac
  seal_binding_drop "$1" "$2" || :
  return 1
}

# BIND_SESSION_ACTS — the acts that bind, and so the only words a session line's `by` carries.
BIND_SESSION_ACTS="engage bind write"

# bind_sessions <plan> [<root>] -> the sessions the run holds, one per line, in the order they
# bound (each once); exit 1 when the plan is not a readable file. They are the reader's answer
# (lib/reader.sh `reader_q_sessions`: the run's bind events), and an id outside the marker's own shape rule ([A-Za-z0-9_-],
# not `unknown`) is skipped: a reader turns an id into a transcript path, so a hand-typed `../x`
# must never reach one.
#
# A WITNESS IS A BINDING ACT. A bind event
# can be written by a hand or an agent and reads exactly as one `bind_plan` wrote. What only
# the binding act leaves is the marker: `bind_plan` writes `<root>/.bionic/tmp/engaged-<sid>.state`
# naming the plan BEFORE it writes the line. So with a <root> (the root the reader acts in), a line
# is admitted only when that session's marker under <root> names this plan, read through
# `session_plan` (lib/run.sh: the sid shape, a symlink refused, CRLF, the four no-binding shapes)
# and compared through `_bind_resolve` on both sides, as `bind_holders` compares; it prints bare.
# Every other line prints `<sid> (no binding act)`, the refusal lib/said.sh files in SAID_REFUSED
# unchanged, and a reader with no `session_plan` refuses every line. THE LIMIT, accepted at
# A-orch-59: the marker is a sweep class (lib/patrol.sh), so once a `/clear` predecessor is dead
# and swept its line is refused, and the words it typed count only while its marker stands.
# Without a <root> it is the record as written, every session bare: `bind_record_session` asks it
# whether the run already holds the session, which is a question about the record, not about a witness.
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

# _bind_session_ids <plan> -> the ids of the sessions the run holds, each once, in order (above), the reader's answer held
# with the run's place (lib/proof.sh `proof_sessions_held`, beside this file), since every engagement asks it; nothing
# when it cannot be loaded or cannot answer.
_bind_session_ids() {
  bionic_need proof.sh proof_sessions_held && bionic_need fields.sh line_field_v || return 0
  proof_sessions_held "$1" 2>/dev/null | awk -F'|' "$_LINE_FIELDS_AWK"'
    { s = line_kv("session") } s ~ /^[A-Za-z0-9_-]+$/ && s != "unknown" && !(s in got) { got[s] = 1; print s }'
}

# bind_record_session <plan> <sid> <act> -> the session's bind event appended to the run's log, once.
#   0 recorded · 1 present · 2 act (not one of BIND_SESSION_ACTS) · 3 failed; BIND_SESSION
#   names which. Prints nothing.
#
# PRESENCE IS READ FROM THE WHOLE LIST. The ids are collected, then tested, so no reader sits on a
# writer's pipe to quit at the first match: under `set -o pipefail` a writer killed by that closed
# pipe fails the pipeline, a session the run holds reads absent, and the call appends it again. The
# writer, lib/proof.sh beside this file, is loaded only when an event is owed, so an engagement of a
# session the run holds reads the reader and nothing more.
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

# run_bind_lineage <plan abs|""> <self sid> -> the sessions of the run, one per line: every session that
# bound <plan> (`bind_sessions`, the run's own bind events), with <self sid> added, since a session may not
# have recorded its own bind event yet. An empty or unreadable plan is just <self sid>. This is the one
# reader of a run's session set; a BOUND command scopes its roster reads to it, so it walks its own run's
# rosters and no other run's (REQ-2, AC-2.1) — `adopt` (hooks/poker/roster.sh) and the launches read the
# sitrep forecast folds (hooks/poker/sitrep.sh) both ask it, rather than each walking every roster to find out.
_RUN_LINEAGE_KEY=""; _RUN_LINEAGE=""
run_bind_lineage() {
  local plan="${1:-}" self="${2:-}" out=""
  # Memoised per <plan>|<self> for the process: a command asks it once in `adopt` and once in each launches
  # read, and the bind events do not move inside one command. The key carries both operands so a second run
  # in one process (a test harness) cannot be served the first run's set.
  if [ "$_RUN_LINEAGE_KEY" = "$plan|$self" ]; then printf '%s\n' "$_RUN_LINEAGE"; return 0; fi
  if [ -n "$plan" ] && [ -f "$plan" ] && declare -F bind_sessions >/dev/null 2>&1; then
    out="$(bind_sessions "$plan" 2>/dev/null)"
  fi
  if [ -n "$out" ]; then _RUN_LINEAGE="$out
$self"; else _RUN_LINEAGE="$self"; fi
  _RUN_LINEAGE_KEY="$plan|$self"
  printf '%s\n' "$_RUN_LINEAGE"
}

# bind_holders <root> <sid> <plan> -> 0 and BIND_HOLDERS = the OTHER sessions whose marker
# names <plan>, one id per line; 1 and BIND_HOLDERS empty when none does.
#
# THE MARKERS ARE READ THROUGH `session_plan`, so every guard the readers apply applies
# here too: the sid shape rule (a file whose id `engaged_marker_path` refuses is skipped,
# never read), a symlinked marker skipped before it is followed, CRLF translated, and the
# four "no binding" shapes — absent, empty, no `plan=`, `plan=none` — naming nothing.
# The caller's own marker is skipped by id: a session never holds a run against itself.
bind_holders() {  # <root> <sid> <plan>
  local root="$1" self="$2" plan="$3"
  local mine dir want f base osid op
  BIND_HOLDERS=""
  mine=$(engaged_marker_path "$root" "$self") || return 1
  want=$(_bind_resolve "$plan") || return 1
  dir=$(dirname "$mine")
  # Each `session_plan` below asks the binding record first; its home is resolved once, here.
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
