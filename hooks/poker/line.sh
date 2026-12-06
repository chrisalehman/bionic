# shellcheck shell=bash
# hooks/poker/line.sh — the landing line's verbs: a record row lands itself, the run's numbers and hand-holds, the
# release entry's parts, the release note and the pull request. A part of hooks/session-poker.sh, which sets every
# global and loads it; defines functions only.

# A test, verify or review row writes a record and no code, so it has no tree and no `ready`: the tick lands it once
# its writer ended with its contract met (`record_row_land`). No verb lands one.
#
# row_writer <roster> <plan> <row> <agent cell> -> sets ROW_WRITER, `ready`'s answer (lib/line.sh `line_row_writer`),
# empty when the row names no one; 1 when the library cannot be loaded.
row_writer() {  # <roster> <plan> <row> <agent cell>
  ROW_WRITER=""
  bionic_need line.sh line_row_writer || return 1
  line_row_writer "$@"
  ROW_WRITER="$LINE_WRITER"
  return 0
}

# deliver_check -> for the row $PV_ID of $PV_PLAN, sets RL_COMMIT, RL_AT and RL_ARTIFACT, or exits: 0 with nothing
# written when the row is already landed, 2 on a refusal naming what is missing and the call that answers it. In order:
#   - the row is in `## Tasks`, `pending` or `active`;
#   - it has no tree and its Files write nothing the head carries (`units_writes_head`): a tree lands through `ready`;
#   - a live review row (`units_live_rows`) lands only when every question it carries reads covered at the working
#     head (`units_live_held`), the refusal naming each that is not;
#   - its artifact: the `## Tasks` artifact cell, else the one record under `<docs-root>/record/` its Files name (not a
#     `.progress.md` or `assumptions.md`); it exists, is no symbolic link and lies under `record/`. None or several is
#     refused, naming the cell to edit;
#   - a row that owes a registration has it (walk, regression, review proof naming the record);
#   - the working head reads as a commit;
#   - no ruling for the row's writer is unread.
deliver_check() {
  local row kind files wt status art docs drel abs real rel e n=0 cands="" call fix wb head sid roster rulings live lrc pl
  call="bash $HOOK_DIR/session-poker.sh"
  if ! bionic_need proof.sh proof_branch_head; then
    die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; the plan is unchanged."
    exit 2
  fi
  row="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v id="$PV_ID" '$1 == id { print; exit }')"
  if [ -z "$row" ]; then
    die "REFUSED — the ## Tasks table of $PV_PLAN carries no row $PV_ID; the plan is unchanged."
    exit 2
  fi
  kind="$(units_field "$row" kind)"; files="$(units_field "$row" Files)"
  wt="$(units_field "$row" worktree)"; status="$(units_field "$row" status)"
  case "$status" in
    landed) say "$PV_ID is already landed; nothing was written."; exit 0 ;;
    pending|active) : ;;
    *) die "REFUSED — $PV_ID reads $(clean "$status"), and only a pending or active row lands; the plan is unchanged."; exit 2 ;;
  esac
  case "$wt" in
    *[A-Za-z0-9]*)
      die "REFUSED — $PV_ID has a tree of its own ($(clean "$wt")), and a row with a tree lands through ready, from that tree: bash <plugin-root>/scripts/spawn-worktree.sh ready. The plan is unchanged."
      exit 2 ;;
  esac
  if units_writes_head "$files"; then
    die "REFUSED — the Files of $PV_ID ($(clean "$files")) write the head, and a row that writes the head lands through ready from its tree: bash <plugin-root>/scripts/spawn-worktree.sh ready. The plan is unchanged."
    exit 2
  fi
  if [ -n "$(units_live_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v id="$PV_ID" '$1 == id')" ]; then
    live="$(units_live_held "$PV_PLAN" "$PV_ID")"; lrc=$?
    if [ "$lrc" -ne 0 ]; then
      die "REFUSED — $PV_ID is a live review row (it reads live:head), and it lands only once the judge reads every question it carries covered at the working head; not covered there: $(printf '%s\n' "$live" | awk 'NF { printf "%s%s", (n++ ? ", " : ""), $0 }'). Register the review at the head (proof-add review), then deliver again. The plan is unchanged."
      exit 2
    fi
  fi
  docs="$(docs_root "$PV_REPO")"; docs="$(cd "$docs" 2>/dev/null && pwd -P)"
  drel=""; case "$docs" in "$PV_REPO"/*) drel="${docs#"$PV_REPO"/}" ;; esac
  art="$(poker_brief_cell "$PV_PLAN" Tasks "$PV_ID" artifact 2>/dev/null)" || art=""
  case "$art" in *[A-Za-z0-9]*) : ;; *) art="" ;; esac
  if [ -z "$art" ]; then
    while IFS= read -r e; do
      e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"; e="${e#!}"; e="${e#./}"
      case "$e" in *[A-Za-z0-9]*) : ;; *) continue ;; esac
      case "$e" in *.progress.md|assumptions.md|*/assumptions.md) continue ;; esac
      case "$e" in record/*) : ;; "${drel:-/}"/record/*) : ;; *) continue ;; esac
      n=$((n + 1)); cands="${cands:+$cands, }$e"; art="$e"
    done <<DELIVER_FILES
$(printf '%s\n' "$files" | tr ',' '\n')
DELIVER_FILES
    if pv_header_cells "$PV_PLAN" tasks 2>/dev/null | /usr/bin/grep -ix artifact >/dev/null; then
      fix="edit the artifact cell of $PV_ID in the plan to <path>, $PLAN_EDIT_HOW"
    else
      fix="edit the Files cell of $PV_ID in the plan to name <path>, $PLAN_EDIT_HOW"
    fi
    if [ "$n" -eq 0 ]; then
      die "REFUSED — $PV_ID names no artifact: no artifact cell names one and its Files name no record under record/; name it: $fix; the next tick lands it."
      exit 2
    fi
    if [ "$n" -gt 1 ]; then
      die "REFUSED — $PV_ID names no artifact in an artifact cell and its Files name $n records ($(clean "$cands")); name the one it delivers: $fix; the next tick lands it."
      exit 2
    fi
  fi
  case "$art" in
    *[[:space:]]*|*'|'*)
      die "REFUSED — the artifact $(clean "$art") of $PV_ID carries a blank or a |, which no plan cell can hold; the plan is unchanged."
      exit 2 ;;
  esac
  # A path as the plan spells it: absolute, from the docs root (`record/…`), or from the repository (`.bionic/docs/…`).
  case "$art" in
    /*) abs="$art" ;;
    record/*) abs="$docs/$art" ;;
    *) abs="$PV_REPO/$art" ;;
  esac
  if [ -L "$abs" ]; then
    die "REFUSED — the artifact $(clean "$art") of $PV_ID is a symbolic link, and what it points at can change after the landing; copy the record to that path; the next tick lands it."
    exit 2
  fi
  if [ ! -f "$abs" ]; then
    die "REFUSED — the artifact of $PV_ID, $(clean "$art"), does not exist (read as $(clean "$abs")); write it, and the next tick lands it."
    exit 2
  fi
  real="$(cd "$(dirname "$abs")" 2>/dev/null && pwd -P)/$(basename "$abs")"
  case "$real" in
    "$docs"/record/*) rel="${real#"$docs"/}" ;;
    *)
      die "REFUSED — the artifact $(clean "$art") of $PV_ID is not under record/ of the docs root ($docs/record/), and a record row delivers a record; the plan is unchanged."
      exit 2 ;;
  esac
  # A row that owes a registration lands on it, never on its file standing. RL_WALK names a walk row's record.
  if [ "$kind" = verify ]; then
    case "$rel" in record/*/walk.md) case "${rel#record/}" in */*/*) : ;; *) RL_WALK="$rel" ;; esac ;; esac
  fi
  if [ "$kind" = review ] || [ -n "$RL_WALK" ] || [ "$kind" = test ]; then
    pl="$(proof_lines "$PV_PLAN")" \
      || { die "REFUSED — the run's facts cannot be read, so whether the registration $PV_ID owes stands is not known; the next tick asks again."; exit 2; }
  fi
  if [ "$kind" = review ]; then
    if [ -z "$(printf '%s\n' "$pl" | awk -v rec="$rel" "$(proof_awk)"'
        proof_fields($0) && PROOF_KIND == "review" && PROOF_EVIDENCE == rec { print "y"; exit }')" ]; then
      die "REFUSED — $PV_ID is a review row and no review proof of the run names its record $rel; register the review first: $call proof-add review $rel --question <q> --reader <name>; the next tick lands it."
      exit 2
    fi
  fi
  # The working branch's ref (`proof_branch_head`), so a merged branch whose worktree is gone still lands its rows.
  wb="$(plan_working_branch "$PV_PLAN")"
  head="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || head=""
  case "$head" in
    [0-9a-f]*) [ "${#head}" -eq 40 ] || head="" ;;
    *) head="" ;;
  esac
  if [ -z "$head" ]; then
    die "REFUSED — the plan's working-branch ${wb:-(none named)} names no commit in $PV_REPO, so there is no head to land $PV_ID at; name the branch in the plan's header (working-branch: <branch>); the next tick lands it."
    exit 2
  fi
  if [ -n "$RL_WALK" ] && [ -z "$(printf '%s\n' "$pl" | awk -v rec="$RL_WALK" "$(proof_awk)"'
      proof_fields($0) && PROOF_KIND == "walk" && PROOF_EVIDENCE == rec { print "y"; exit }')" ]; then
    die "REFUSED — $PV_ID is the walk row and no walk proof names its record $RL_WALK; register the walk: $call proof-add walk $RL_WALK, and the next tick lands it."
    exit 2
  fi
  if [ "$kind" = test ] && [ -z "$(printf '%s\n' "$pl" | awk -v h="$head" "$(proof_awk)"'
      proof_fields($0) && PROOF_KIND == "regression" && PROOF_HEAD == h { print "y"; exit }')" ]; then
    die "REFUSED — $PV_ID is a regression row and no whole run's proof stands at the working head ${head:0:12}; register the run: $call proof-add regression <its log>, and the next tick lands it."
    exit 2
  fi
  # An integrate row lands with the entry's reviews rendered: its pull request would never carry a part rendered
  # after it. Nothing to render holds nothing back.
  if [ "$kind" = integrate ]; then
    if ! bionic_need line.sh line_reviews_state \
       || ! e="$(mktemp "${TMPDIR:-/tmp}/deliver-reviews.XXXXXX")"; then
      die "REFUSED — $PV_ID is the integrate row, and whether the release entry lists the plan's reviews cannot be read (lib/line.sh from $BIONIC_LIB); the plan is unchanged."
      exit 2
    fi
    if ! line_reviews_state "$PV_PLAN" "$PV_REPO" "$head" "$wb" "$e"; then
      rm -f "$e"
      die "REFUSED — $PV_ID is the integrate row, and whether the release entry lists the plan's reviews cannot be read: $LINE_RV_SAID; the plan is unchanged."
      exit 2
    fi
    rm -f "$e"
    if [ "$LINE_RV_STATE" = renders ]; then
      die "REFUSED — $PV_ID is the integrate row, and the $LINE_RV_VER entry's ### The reviews on $wb does not list the plan's $LINE_RV_N review and waiver lines, so its pull request would carry the entry without them; render them before the pull request: $call reviews-part $PV_ID; the next tick lands it."
      exit 2
    fi
  fi
  # An unread ruling holds the landing: a record row never commits, so this is its only gate. A ruling met here is
  # printed and stamped shown (`ruling_take_unread`), and the row lands at the next tick.
  sid="$(session_id)" || sid=""
  roster="$(roster_path "$PV_REPO" "$sid")"
  if ! row_writer "$roster" "$PV_PLAN" "$PV_ID" "$(units_field "$row" agent)"; then
    die "REFUSED — the row's writer cannot be read: lib/line.sh cannot be loaded from $BIONIC_LIB; the plan is unchanged."
    exit 2
  fi
  if [ -n "$sid" ] && declare -F ruling_take_unread >/dev/null 2>&1 \
     && rulings="$(ruling_take_unread "$roster" "$ROW_WRITER" deliver)" && [ -n "$rulings" ]; then
    die "REFUSED — an orchestrator ruling for $(clean "$ROW_WRITER") is unread ($(printf '%s\n' "$rulings" | sed -n 's/^bionic ruling \([^ ]*\) .*/\1/p' | paste -sd, - | sed 's/,/, /g')); read it below, act on it; the next tick lands it."
    printf '%s\n' "$rulings" >&2
    exit 2
  fi
  RL_COMMIT="$head"; RL_AT="$(iso_now)"; RL_ARTIFACT="$art"
}

# landing_report (`landing-report [--rows]`) prints, folded from the run's log (lib/reader.sh `reader_events`) and the
# gate's request files, and decides nothing (the tick prints it outside its digest):
#
#   landings: queue=<n> hand=<n> git=<n> · ready-to-landed median=<m>m p75=<m>m max=<m>m · runs: green=<n> red=<n> none=<n> discarded=<n> red-then-green=<n> run=<n> absent=<n> reused=<n> · waited median=<s>s · killed=<n>
#
# and with rows, one line per landed row in the record's order, each counted run carrying promised= or actual=
# indented under it (`-` for a missing field; ratio `-` then or over a promise of 0):
#
#   <row> <kind> ready=<ISO|-> landed=<ISO> minutes=<m|-> runs=<n> line= build= suites= rework= publish= nodrain= gate=<m|-> width=<J|->
#     <suite> <result> promised=<s>s|- actual=<s>s|- ratio=<actual over promised, %.2f>|-
#
# The wait splits a queue landing's window (the row's first `ready` since it last landed, to its `published`; %.1f
# minutes); each second goes to the first part that holds it, so the six sum to minutes:
#   rework   each `returned` (red, conflict, guard) to the row's next `ready`
#   nodrain  a `drain state=stop` to the next `drain state=start`
#   suites   each verdict's `asked=`, else its `admitted=`, to its `at=`, shared by every row of its `batch=`'s `rows=`
#   build    the row's `carry`, or a rebuild's `candidate`, to the next `batch` that holds the row
#   publish  the last green verdict at the published commit to `published`
#   line     the rest
# gate is of suites, not beside it: its seconds that also lie from a verdict's `asked=` to its admission, or to its
# `at=` when never admitted.
# Read from the landing record alone (the gate's requests are pruned). A counted verdict with no `admitted=` leaves
# every part but rework `-`; `admitted=-` adds no admitted time. width is the last numeric `width=` on the row's
# verdicts, `-` for none. A hand or git landing, or a queue landing with no ready, prints `-` for all.
#
# Ready-to-landed: a queue landing's `published` less its row's first `ready` since it last landed. Median and p75
# interpolate linearly over the sorted minutes; an empty set prints 0. Runs count `verdict` events by result, a row's
# by inclusion: at one of its own commits since its last landing (a `ready` or `candidate` commit=); the accepted
# head's own run and a `probe=` verdict count nowhere; a row with no candidate since its last landing counts every
# verdict under its id. Red-then-green: a red then a green for one row, commit and suite, no `ready` between. Run counts
# `ev=run` lines. Absent and reused count `result=absent`, `reused=` verdicts by inclusion, adding nothing to runs=,
# width= or promise lines.
# Waited median: the rows' time outside rework and outside the suites less their gate, 0 when none computes. Killed is
# read from the gate (`_gate_open` through `_gate_read`): a request ended with an exit over 128, or admitted with a
# dead holder and no `ended`, whose `tree=` is under the project, asked at or after the record's first `line/v1` event.
# Times are the events' own `at=`. A landing with no kind is not measured. With no `line/v1` events it prints
# `landings: unmeasured — the landing record holds no line/v1 events` and no row.
# Fail-soft: a `ready`, `verdict`, `returned` or `published` line lacking a field it needs is skipped and counted on
# one stderr line; an unknown request field is ignored. The gate's lock is not taken.
_lr_reader() {  # -> 0 once the reader (lib/reader.sh, through lib/proof.sh's loader) is loaded
  bionic_need proof.sh _proof_reader_load && _proof_reader_load
}
_lr_plan() {  # <plan or landing record> -> the plan; a record is its plan's when the reader joins that plan to its directory
  local dir name docs c
  case "$1" in *.plan.md) [ -f "$1" ] && printf '%s\n' "$1"; return ;; esac
  _lr_reader || return 1
  dir="${1%/*}"; name="${dir##*/}"; docs="$(cd "${dir%/*}/.." 2>/dev/null && pwd -P)" || return 1
  for c in "$docs/plans/$name.plan.md" "$docs"/plans/*/"$name.plan.md" "$docs/incidents/$name.plan.md" "$docs"/incidents/*/"$name.plan.md"; do
    [ -f "$c" ] && [ "$(reader_record "$c" 2>/dev/null)" = "$docs/record/$name" ] && { printf '%s\n' "$c"; return 0; }
  done
  return 1
}
# A plan the reader cannot join to a record has no log, and so no line.
_lr_lines() { local l; l="$(reader_log "$1" 2>/dev/null)" || return 0; bionic_need line.sh line_lines && line_lines "$l"; }
_lr_events() {  # <plan> [instant] -> the run's lines as the reader reads them, those written after <instant> left out
  local l
  _lr_reader || return 0
  l="$(_lr_lines "$1" 2>/dev/null)" || return 2
  printf '%s\n' "$l" | awk -F'|' -v t="${2:-}" "$_READER_AWK"'NF > 1 && (t == "" || line_kv("at") == "" || line_kv("at") <= t)'
}
landing_unmeasured() {  # <plan or landing record> -> rc 0 when its run holds landings and none the line recorded
  local plan
  _lr_reader || return 1
  plan="$(_lr_plan "$1")" || return 1
  _lr_events "$plan" | _lr_unmeasured
}
_lr_unmeasured() {  # stdin: the run's lines -> rc 0 when a landing stands and no line of the landing line's own does
  awk -F'|' "$_READER_AWK"'
    { e = ev() } e == "published" && (line_kv("kind") == "" || line_kv("kind") == "record" || line_kv("kind") == "close") { l = 1; next }
    e ~ /^(ready|candidate|verdict|returned|published|run)$/ { m = 1 }
    END { exit !(l && !m) }'
}
landing_report() {  # <plan or landing record> <project root> <rows yes|no> [instant] -> the line [and rows]; rc 0
  local plan="" out mal=""
  _lr_reader || { die "landing-report — the reader (lib/reader.sh) cannot be loaded from $BIONIC_LIB"; return 0; }
  plan="$(_lr_plan "$1")" || plan=""
  # Inside a command holding the bound run's fold, the report is derived once (`_proof_derive`).
  if [ -n "$plan" ] && [ -n "${POKER_HELD_RUN:-}" ] && [ "$plan" -ef "$POKER_HELD_RUN" ] && _proof_derive_ready "$POKER_HELD_RUN"; then
    out="$(_proof_derive landing_report "$POKER_HELD_RUN"$'\035'"$2"$'\035'"${4:-}" _lr_made "$POKER_HELD_RUN" "$2" "${4:-}")"
  else
    out="$(_lr_made "$plan" "$2" "${4:-}")"
  fi
  case "$out" in *$'\n#malformed '*) mal="${out##*$'\n#malformed '}"; out="${out%$'\n#malformed '*}" ;; esac
  [ "$3" = yes ] || out="${out%%$'\n'*}"
  printf '%s\n' "$out"
  [ -z "$mal" ] || die "landing-report — $mal malformed landing line(s) skipped in the run of $1"
  return 0
}
_lr_made() {  # <plan, or empty> <project root> [instant] -> the line, the rows, and `#malformed <n>` when any was skipped
  local root="$2" lines="" dead reqs="" row
  [ -z "$1" ] || lines="$(_lr_events "$1" "${3:-}")"
  # lib/gate.sh's reader and rule (`_gate_open`), lock-free. No gate library, no requests.
  _G_ROWS=""; ! declare -F _gate_pass >/dev/null 2>&1 \
    || _gate_pass "${BIONIC_GATE_DIR:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate}"/requests/[0-9]* 2>/dev/null
  while IFS= read -r row <&3; do
    _gate_take "$row" && [ ! -L "$_G_FILE" ] || continue
    case "${_G_FILE##*/}" in *[!0-9]*) continue ;; esac
    _R_state=''; _gate_open 2>/dev/null
    dead=0
    case "$_R_state" in
      killed|dying) dead=1 ;;
      ended) case "${_R_rc:-}" in ''|*[!0-9]*) ;; *) [ "$_R_rc" -le 128 ] || dead=1 ;; esac ;;
    esac
    reqs="${reqs}${_R_asked}	${_R_admitted}	${_R_tree}	${dead}
"
  done 3<<< "$_G_ROWS"
  if [ -n "$lines" ] && printf '%s\n' "$lines" | _lr_unmeasured; then
    printf 'landings: unmeasured — the landing record holds no line/v1 events\n'; return 0
  fi
  printf '%s' "$reqs" | awk -F'|' -v root="$root" -v rows=yes "$_PATROL_ISO_AWK${_READER_AWK:-}"'
    function num(s) { return s ~ /^[0-9]+$/ }
    # put <part> <from> <to>: an interval of a part, clipped to the window [W0, W1]; its ends are bounds of the sweep.
    function put(k, a, b) { if (a < W0) a = W0; if (b > W1) b = W1; if (b > a) { nI[k]++; IS[k, nI[k]] = a; IE[k, nI[k]] = b; B[++nb] = a; B[++nb] = b } }
    # iv <row> <part> <from> <to>: an interval of a row, part 3 its suites, 4 its build, 7 the gate inside the suites.
    function iv(r, k, a, b) { VS[r, k, ++NV[r, k]] = a; VE[r, k, NV[r, k]] = b }
    function held(k, x,   i) { for (i = 1; i <= nI[k]; i++) if (IS[k, i] <= x && x < IE[k, i]) return 1; return 0 }
    function sortn(a, n,   i, j, t) { for (i = 2; i <= n; i++) { t = a[i]; for (j = i - 1; j >= 1 && a[j] > t; j--) a[j + 1] = a[j]; a[j + 1] = t } }
    function pct(a, n, p,   pos, lo, fr) {
      if (n == 0) return 0
      sortn(a, n); pos = p * (n - 1); lo = int(pos); fr = pos - lo
      return (lo + 1 < n) ? a[lo + 1] + (a[lo + 2] - a[lo + 1]) * fr : a[lo + 1]
    }
    phase == 0 { split($0, q, "\t"); nq++
      qa[nq] = q[1]; qd[nq] = q[2]; qt[nq] = q[3]; qx[nq] = q[4]; next }
    (et = ev()) == "" { next }
    # the kinds the landing record holds alone: the first of them opens the window the gate requests are counted in
    et !~ /^(ready|carry|candidate|batch|verdict|returned|published|run|drain|standing|stalled|walk|hand|admitted|void)$/ { next }
    # a landing no line ran, a record row or close-out or an older plan line, is no line landing
    et == "published" && (line_kv("kind") == "" || line_kv("kind") == "record" || line_kv("kind") == "close") { next }
    # NO DRAINER: from the stop of a drainer to the start of the next, a gap of the line, not of one row.
    et == "drain" { e = iso2epoch(line_kv("at")); if (e < 0) next
      if (line_kv("state") == "stop") { ds[++nd] = e; de[nd] = "" } else if (nd && de[nd] == "") de[nd] = e
      next }
    {
      rk = line_kv("row"); e = iso2epoch(line_kv("at"))
      g = rk SUBSEP (gen[rk] + 0)
      if (et == "run") nrl++
      if (et == "verdict" && line_kv("kind") == "regression") next   # facts of the whole run, no row ran them
      if ((et == "candidate" || et == "ready") && line_kv("commit") != "") ownc[g SUBSEP line_kv("commit")] = 1
      if (et == "candidate") hasc[g] = 1
      if (et == "candidate" && e >= 0 && !(rk in fc)) fc[rk] = e
      if ((et == "carry" || et == "candidate") && e >= 0 && !(rk in bs)) bs[rk] = e
      if (et == "batch") { brw[line_kv("id")] = line_kv("rows"); nr = split(line_kv("rows"), br, ",")
        for (i = 1; i <= nr; i++) if (br[i] in bs) { if (e >= 0) iv(br[i], 4, bs[br[i]], e); delete bs[br[i]] } }
      if (et != "ready" && et != "verdict" && et != "returned" && et != "published") { if (e >= 0 && t0 == "") t0 = e; next }
      if (rk == "" || e < 0) { mal++; next }
      if (et == "verdict" && (line_kv("suite") == "" || line_kv("result") !~ /^(green|red|none|discarded|absent)$/)) { mal++; next }
      if (et == "published" && line_kv("kind") !~ /^(queue|hand|git)$/) { mal++; next }
      if (t0 == "") t0 = e
      iso[e] = line_kv("at")
      if (et == "verdict" && line_kv("result") != "absent" && line_kv("width") ~ /^[0-9]+$/) wd[rk] = line_kv("width")
    }
    et == "returned" { delete bs[rk]; if (e >= 0) { nrw[rk]++; rs[rk, nrw[rk]] = e; re[rk, nrw[rk]] = "" }; next }
    et == "ready" {
      if (!(rk in rdy)) rdy[rk] = e
      for (i = nrw[rk]; i >= 1 && re[rk, i] == ""; i--) re[rk, i] = e
      span[rk]++; next
    }
    et == "verdict" {
      # THE SUITES and the gate inside them, for every row of the batch.
      ad = line_kv("admitted"); as = line_kv("asked"); s0 = (num(as) ? as : ad); ru = (line_kv("reused") ~ /^[0-9a-f]+$/)
      nr = split((line_kv("batch") in brw) ? brw[line_kv("batch")] : rk, br, ",")
      for (i = 1; i <= nr && !ru; i++) { if (num(s0)) iv(br[i], 3, s0 + 0, e); if (num(as)) iv(br[i], 7, as + 0, num(ad) ? ad + 0 : e) }
      if (line_kv("result") == "green") lgc[line_kv("commit")] = e
      # A PROBE judges a red and proves nothing for the row: one naming probe=, or a run at no commit of the row itself.
      if (line_kv("probe") ~ /^[^-]/ || ((g in hasc) && !((g SUBSEP line_kv("commit")) in ownc))) next
      if (ru) { cnt["reused"]++; next }
      res = line_kv("result"); cnt[res]++
      if (res == "absent") next   # a suite the row removed: no run, counted beside the runs only
      nrun[rk]++
      # THE PROMISE AND THE ACTUAL: one line per counted run that carries either field.
      if (line_kv("promised") != "" || line_kv("actual") != "") {
        vp = (num(line_kv("promised")) ? line_kv("promised") : "-"); va = (num(line_kv("actual")) ? line_kv("actual") : "-")
        vr = ((vp != "-" && va != "-" && vp + 0 > 0) ? sprintf("%.2f", va / vp) : "-")
        sv[rk] = sv[rk] sprintf("  %s %s promised=%s actual=%s ratio=%s\n", line_kv("suite"), res, (vp == "-" ? "-" : vp "s"), (va == "-" ? "-" : va "s"), vr)
      }
      # No admitted= at all makes the row uncomputable.
      if (ad == "") noad[rk] = 1
      vk = rk SUBSEP span[rk] SUBSEP line_kv("commit") SUBSEP line_kv("suite")
      if (res == "red") red[vk] = 1
      else if (res == "green" && (vk in red)) { rtg++; delete red[vk] }
      next
    }
    et == "published" {
      k = line_kv("kind"); kinds[k]++; n++
      prow[n] = rk; pk[n] = k; pat[n] = line_kv("at"); pruns[n] = nrun[rk] + 0
      psv[n] = sv[rk]
      pfrom[n] = ((rk in rdy) ? rdy[rk] : "")
      if (k == "queue" && pfrom[n] != "") { pmin[n] = (e - pfrom[n]) / 60; mins[++nm2] = pmin[n] }
      # THE PARTS, over the window [first ready, published]: each second goes to the first part that holds it, rework,
      # no drainer, suites, build, publish, and the line holds the rest; the gate is the seconds of the suites it also holds.
      pl[n] = pbd[n] = ps[n] = prw[n] = ppb[n] = pn[n] = pg[n] = pwd[n] = "-"
      if (k == "queue" && pfrom[n] != "") {
        W0 = pfrom[n]; W1 = e; nb = 0; split("", nI); split("", P); B[++nb] = W0; B[++nb] = W1
        for (pt = 3; pt <= 7; pt++) for (i = 1; i <= NV[rk, pt]; i++) put(pt, VS[rk, pt, i], VE[rk, pt, i])
        for (i = 1; i <= nrw[rk]; i++) put(1, rs[rk, i], re[rk, i] == "" ? e : re[rk, i])
        for (i = 1; i <= nd; i++) put(2, ds[i], de[i] == "" ? e : de[i])
        if (line_kv("commit") in lgc) put(5, lgc[line_kv("commit")], e)
        sortn(B, nb)
        for (i = 1; i < nb; i++) if (B[i + 1] > B[i]) { x = (B[i] + B[i + 1]) / 2
          for (j = 1; j < 6 && !held(j, x); j++); P[j] += B[i + 1] - B[i]; if (j == 3 && held(7, x)) P[7] += B[i + 1] - B[i] }
        prw[n] = sprintf("%.1f", P[1] / 60)
        if (!(rk in noad)) {
          pn[n] = sprintf("%.1f", P[2] / 60); ps[n] = sprintf("%.1f", P[3] / 60); pbd[n] = sprintf("%.1f", P[4] / 60)
          ppb[n] = sprintf("%.1f", P[5] / 60); pl[n] = sprintf("%.1f", P[6] / 60); pg[n] = sprintf("%.1f", P[7] / 60)
          wts[++nw] = W1 - W0 - P[3] + P[7] - P[1]
        }
        if (rk in wd) pwd[n] = wd[rk]
      }
      delete rdy[rk]; nrun[rk] = 0; delete fc[rk]; delete wd[rk]; delete noad[rk]; delete bs[rk]; nrw[rk] = NV[rk, 3] = NV[rk, 4] = NV[rk, 7] = 0
      delete sv[rk]
      gen[rk]++
    }
    END {
      for (i = 1; i <= nq; i++) {
        inq[i] = (t0 != "" && num(qa[i]) && qa[i] >= t0 && (qt[i] == root || index(qt[i], root "/") == 1))
        if (inq[i] && num(qd[i]) && qx[i] == 1) killed++
      }
      wm = pct(wts, nw, 0.5)
      printf "landings: queue=%d hand=%d git=%d · ready-to-landed median=%.1fm p75=%.1fm max=%.1fm · runs: green=%d red=%d none=%d discarded=%d red-then-green=%d run=%d absent=%d reused=%d · waited median=%ds · killed=%d\n",
        kinds["queue"], kinds["hand"], kinds["git"], pct(mins, nm2, 0.5), pct(mins, nm2, 0.75), pct(mins, nm2, 1),
        cnt["green"], cnt["red"], cnt["none"], cnt["discarded"], rtg, nrl, cnt["absent"], cnt["reused"], int(wm + 0.5), killed
      if (rows == "yes") for (r = 1; r <= n; r++) {
        rd = "-"; mn = "-"
        if (r in pmin) { rd = iso[pfrom[r]]; mn = sprintf("%.1f", pmin[r]) }
        printf "%s %s ready=%s landed=%s minutes=%s runs=%d line=%s build=%s suites=%s rework=%s publish=%s nodrain=%s gate=%s width=%s\n",
          prow[r], pk[r], rd, pat[r], mn, pruns[r], pl[r], pbd[r], ps[r], prw[r], ppb[r], pn[r], pg[r], pwd[r]
        if (psv[r] != "") printf "%s", psv[r]
      }
      if (mal) printf "#malformed %d\n", mal
    }' phase=0 - phase=1 /dev/fd/3 3<<< "$lines"
}

# landing-report --hand-holds prints, under the landings line, the uses of the verbs that step round the machine,
# each kind counted from the one line its verb wrote:
#
#   hand-holds: total=<n> · acts=<n> · by-hand=<n> · stop-runs=<n> · declines=<n> · lifts=<n> · amends=<n> · holds=<n> · extensions=<n> · waivers=<n> · second-regressions=<n> · adoptions=<n> · fixed=<n> · needs-you=<n>
#
# Prose is never read: anything no verb recorded counts nothing.
#
#   acts           every line the hands question answers (`reader_q_hands`) but a late turn end (`what=turn-end-unjudged`),
#                  which ran out of time unjudged and is no act: the release card's so-far count and the sum of its
#                  lines per kind. It is not a part of total=, whose kinds count a wider set.
#   by-hand        the record's `ev=published|…|kind=hand|…`, one per landing; `what=bypass`.
#   stop-runs      the log's `run/v1|ev=hand|what=stop-run|…`, one per `stop-run` that stopped a run or ended a request; `what=end`.
#   declines       the log's `stop` events with `state=decline` and `state=lift`, history only: no verb writes either,
#   lifts          and the Stop hook's `stop` event carries `state=ok` or `state=hold` only.
#   amends         the log's `run/v1|ev=hand|what=amend|…`, `what=hold` and `what=extend`, one per act. The
#   holds          roster row each verb also writes is never a count: a close wipes the rosters, and the run's log
#   extensions     is not.
#   waivers        each waiver event `waive` writes, of a question or a criterion.
#   second-regressions  a whole run a person started (`starter=person` on its `ev=run` line), past the record's
#                  first; a run line naming no starter is counted by its regression proof past the first, unless that
#                  proof cites a log whose run line names one.
#   adoptions      the log's `run/v1|ev=hand|what=adopt|…`, one per agent `adopt` took over.
#   fixed          the log's `finding` events `to=fixed` typed after the first `published` of the row they name (at or
#                  before it is the landing's own business); no landing: unplaced. `by=landing` is never a hand.
#   needs-you      the log's `run/v1|ev=hand|what=refusal|needs=person|…`: a refusal the person had to answer. Printed last.
# Each is placed by its `at=`. A verb act with its own field is never counted as by-hand.
#
# THE WINDOW. `--since <ISO>` and `--until <ISO>` count a line whose time is after the start and at or before the end;
# an absent end is open. An end written to the minute reaches through that minute. A waiver of the date form is placed
# when its whole day falls on one side of each end. A line that cannot be placed is not counted, and with either end
# set the line ends ` · unplaced=<n>`. Read-only; an absent source counts zero; it decides nothing.
_HH_PLACE_AWK='
  function hh_iso(t) { return t ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9](:[0-9][0-9])?Z$/ }
  function hh_day(t) { return t ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ }
  function hh_norm(t) { return (hh_iso(t) && length(t) == 17) ? substr(t, 1, 16) ":00Z" : t }
  # 1 inside the window, 0 outside it, -1 not placeable; HH_S and HH_U are the ends, empty when open
  function hh_place(t,   a, b) {
    if (HH_S == "" && HH_U == "") return 1
    if (hh_iso(t)) { t = hh_norm(t); return ((HH_S == "" || t > HH_S) && (HH_U == "" || t <= HH_U)) ? 1 : 0 }
    if (hh_day(t)) {
      a = t "T00:00:00Z"; b = t "T23:59:59Z"
      if ((HH_S != "" && b <= HH_S) || (HH_U != "" && a > HH_U)) return 0
      return ((HH_S == "" || a > HH_S) && (HH_U == "" || b <= HH_U)) ? 1 : -1
    }
    return -1
  }
  function hh_take(t,   p) { p = hh_place(t); if (p < 0) HH_UNPLACED++; return p > 0 }
  # a line placed against a landing l: inside only when inside the window and after l; with no landing, unplaced.
  function hh_after(t, l,   p) {
    p = hh_place(t)
    if ((HH_S == "" && HH_U == "") || p <= 0) return p
    if (!hh_iso(l)) return -1
    return (hh_norm(t) > hh_norm(l)) ? 1 : 0
  }
  function hh_take_after(t, l,   p) { p = hh_after(t, l); if (p < 0) HH_UNPLACED++; return p > 0 }
  BEGIN { HH_S = hh_norm(HH_S); HH_U = (hh_iso(HH_U) && length(HH_U) == 17) ? substr(HH_U, 1, 16) ":59Z" : hh_norm(HH_U) }
'
hand_holds_report() {  # <landing record> <project root> <plan> [--since <ISO>] [--until <ISO>] -> the one hand-holds line; rc 0, 2 unread
  local plan="$3" hands="" lines="" hand=0 stp=0 dec=0 lif=0 amd=0 hld=0 ext=0 wv=0 fl=0 ado=0 fix=0 acts=0
  local ney=0 since="" until="" u1=0
  shift 3
  while [ $# -ge 2 ]; do
    case "$1" in --since) since="$2" ;; --until) until="$2" ;; esac
    shift 2
  done
  if [ -f "$plan" ] && [ ! -L "$plan" ] && _lr_reader; then
    hands="$(_proof_ask "$plan" reader_q_hands "$plan" 2>/dev/null)" && lines="$(_lr_events "$plan")" || return 2
    read -r hand stp ney fl wv fix dec lif amd hld ext ado u1 acts <<< "$( { printf '%s\n\034\n' "$hands"; printf '%s\n' "$lines"; } \
      | awk -F'|' -v HH_S="$since" -v HH_U="$until" "$_READER_AWK$_HH_PLACE_AWK"'
      $0 == "\034" { part = 1; next }
      # the hands answer: a landing by hand, and each hand event by what its line was
      !part { e = ev(); w = line_kv("what"); t = line_kv("at")
        # placed without counting it unplaced, which stays the count of the kinds below
        if ((e == "hand" && w != "turn-end-unjudged" || e == "published" && line_kv("kind") == "hand") && hh_place(t) > 0) ac++
        if (e == "published" && line_kv("kind") == "hand" && hh_take(t)) n++
        else if (e != "hand") next
        else if ((w == "stop-run" || w == "end") && hh_take(t)) s++
        else if (w == "bypass" && hh_take(t)) n++
        else if (w == "amend" && hh_take(t)) am++
        else if (w == "hold" && hh_take(t)) ho++
        else if (w == "extend" && hh_take(t)) ex++
        else if (w == "adopt" && hh_take(t)) ad++
        # a refusal that named a person as its exit is one the person had to answer
        else if (w == "refusal" && line_kv("needs") == "person" && hh_take(t)) y++
        next }
      { e = ev() }
      # the first landing of each row the line recorded: what a move to fixed is placed against
      e == "published" && line_kv("kind") != "" && !(line_kv("row") in LAND) { LAND[line_kv("row")] = line_kv("at") }
      # a whole run past the first is a hand-hold only when a person started it; a proof of one whose log a run line
      # names a starter for is counted by that run line
      e == "run" && line_kv("starter") != "" && line_kv("log") != "" { started[line_kv("log")] = 1 }
      e == "run" && (line_kv("kind") == "regression" || index(line_kv("log"), "regression-run-")) {
        if (++r > 1 && line_kv("starter") == "person" && hh_take(line_kv("at"))) f++
      }
      e == "proof" && line_kv("kind") == "regression" { pr[++np] = line_kv("evidence"); pa[np] = line_kv("at") }
      # a waiver is the event the waive verb writes, of a question or of a criterion
      e == "waiver" && (line_kv("question") != "" || line_kv("ac") != "") && hh_take(line_kv("at")) { v++ }
      e == "finding" && line_kv("to") == "fixed" && line_kv("by") != "landing" { fr[++nf] = line_kv("row"); fa[nf] = line_kv("at") }
      e == "stop" && line_kv("state") == "decline" && hh_take(line_kv("at")) { d++ }
      e == "stop" && line_kv("state") == "lift" && hh_take(line_kv("at")) { l++ }
      END {
        # the first regression proof is the floor itself; each one past it whose run names no starter is a hand-hold
        for (i = 2; i <= np; i++) { m = split(pr[i], ee, ","); st = 0; for (j = 1; j <= m; j++) if (ee[j] in started) st = 1; if (!st && hh_take(pa[i])) f++ }
        for (i = 1; i <= nf; i++) if (hh_take_after(fa[i], LAND[fr[i]])) x++
        print n + 0, s + 0, y + 0, f + 0, v + 0, x + 0, d + 0, l + 0, am + 0, ho + 0, ex + 0, ad + 0, HH_UNPLACED + 0, ac + 0 }')"
  fi
  printf 'hand-holds: total=%d · acts=%d · by-hand=%d · stop-runs=%d · declines=%d · lifts=%d · amends=%d · holds=%d · extensions=%d · waivers=%d · second-regressions=%d · adoptions=%d · fixed=%d · needs-you=%d' \
    $(( hand + stp + dec + lif + amd + hld + ext + wv + fl + ado + fix + ney )) "$acts" "$hand" "$stp" "$dec" "$lif" "$amd" "$hld" "$ext" "$wv" "$fl" "$ado" "$fix" "$ney"
  if [ -n "$since" ] || [ -n "$until" ]; then printf ' · unplaced=%d' "${u1:-0}"; fi
  printf '\n'
  return 0
}

# The window runs from the plan's approval to the Step-9 `delivered:` once the run reads closed, else to now.
# hand_holds_window <plan> -> `<since|-><TAB><until|-><TAB><delivered|now>`
hand_holds_window() {
  local s="-" u="-" st=now e IFS=$' \t\n'
  if declare -F sitrep_delivered_at >/dev/null 2>&1 && declare -F epoch_iso >/dev/null 2>&1; then
    e="$(sitrep_approved_at "$1" 2>/dev/null)" || return 2
    [ -z "$e" ] || s="$(epoch_iso "$e")"
    e="$(sitrep_delivered_at "$1" 2>/dev/null)" || return 2
    if [ -n "$e" ] && u="$(epoch_iso "$e")" && [ -n "$u" ]; then
      st=delivered
      case "$u" in *:00Z) u="${u%:00Z}Z" ;; esac
    else u="-"; fi
  fi
  printf '%s\t%s\t%s\n' "${s:--}" "${u:--}" "$st"
}

# hand_holds_verb <landing record> <project root> <plan> <since> <until> -> the counts over the window, then the ends
# that bound it, read from records (hand_holds_window) when neither is named; before delivery it runs to now and says so.
hand_holds_verb() {
  local rec="$1" root="$2" plan="$3" since="$4" until="$5" e s u st sw uw no="hand-holds: not read — the run's facts could not be read"
  if [ -n "$since" ] || [ -n "$until" ]; then
    hand_holds_report "$rec" "$root" "$plan" ${since:+--since "$since"} ${until:+--until "$until"} || { printf '%s\n' "$no"; return 2; }
    printf 'hand-holds window: since %s · until %s\n' "${since:-the first line}" "${until:-now}"
    return 0
  fi
  e="$(hand_holds_window "$plan")" || { printf '%s\n' "$no"; return 2; }
  IFS=$'\t' read -r s u st <<< "$e"
  [ "$s" != - ] || s=""
  [ "$u" != - ] || u=""
  if [ -n "$s" ] || [ -n "$u" ]; then hand_holds_report "$rec" "$root" "$plan" ${s:+--since "$s"} ${u:+--until "$u"}
  else hand_holds_report "$rec" "$root" "$plan"; fi || { printf '%s\n' "$no"; return 2; }
  if [ -n "$s" ]; then sw="since $s (the plan's approval)"; else sw="since the first line (the plan has no approval)"; fi
  if [ "$st" = delivered ]; then uw="until $u (delivered:)"; else uw="until now: the run's log holds no delivery yet"; fi
  printf 'hand-holds window: %s · %s\n' "$sw" "$uw"
  return 0
}

# record_row_land <row> -> the record row of $PV_PLAN landed, in a subshell of the tick: every check first
# (`deliver_check`), then the one `published` event, then `line_landing_writes`. Nothing refuses after the event.
# Exits 0 landed or already landed, 2 refused with the reason on stderr, 1 not written.
record_row_land() {
  PV_ID="$1"; RL_WALK=""; ROW_WRITER=""
  plan_verb_id_ok "$PV_ID" || { die "REFUSED — '$(clean "$PV_ID")' is not one row id."; exit 2; }
  deliver_check
  # A row nobody launched is the orchestrator's own, and its landing says so.
  case "$ROW_WRITER" in ''|-|—) ROW_WRITER=orchestrator ;; esac
  line_published_event "$PV_PLAN" "row=$PV_ID" "commit=$RL_COMMIT" kind=record "by=$ROW_WRITER" "why=$RL_ARTIFACT" >/dev/null || {
    die "REFUSED — the run's log cannot take the landing of $PV_ID; nothing is landed."; exit 1; }
  line_landing_writes "$PV_PLAN" "$PV_ID" "$RL_COMMIT" "$RL_AT" \
    || say "UNSETTLED $PV_ID — landed at $RL_COMMIT; the findings it settles are not moved or their asks not closed"
  say "landed $PV_ID — its record $RL_ARTIFACT at the working head $RL_COMMIT"
  exit 0
}

# reviews-part <row> renders the release entry's `### The reviews` (`line_reviews_state`, close-out's renderer too)
# and commits it where `part_target` says, so the branch the pull request is opened from carries it. In the release
# order it refuses until `approved: release` is written, since its last lines are the release reply's waivers. The
# judge holds the commit covered by its parent's check and approval while it is the fresh render (`proof_part_base`).
# The landing record gains `ev=integrate|row=<row>|part=reviews|commit=<c>|branch=<b>|tree=<t>`. Nothing to render, or
# the part already listed: exit 0. The branch leaves the machine only by the person's push.
#
# part_target <plan> <root> [<row>] sets PT_TREE, PT_BRANCH and PT_HEAD: a doc or integrate row active with a tree takes
# the part on its own branch, so its entry lands with it; else the checkout's own branch when it is on one; else (none,
# or a protected one) the working branch, in the checkout holding it, else by the ref alone in <root>. PT_SAID says why
# PT_HEAD is empty.
PT_TREE=""; PT_BRANCH=""; PT_HEAD=""; PT_SAID=""
part_target_row() {
  local rec="$1" root="$2" kind status wt br co
  kind="$(units_field "$rec" kind)"; status="$(units_field "$rec" status)"; wt="$(units_field "$rec" worktree)"
  case "$kind" in doc|integrate) ;; *) return 1 ;; esac
  [ "$status" = active ] || return 1
  case "$wt" in "") return 1 ;; /*) ;; *) wt="$root/$wt" ;; esac
  br="$(git -C "$wt" symbolic-ref --short -q HEAD 2>/dev/null)" || return 1
  [ -n "$br" ] && { _wt_branch_protected "$br"; [ $? -eq 1 ]; } || return 1
  co="$(worktree_checkout_of "$root" "$br")" || return 1
  PT_HEAD="$(git -C "$root" rev-parse --verify -q "refs/heads/$br" 2>/dev/null)" || return 1
  PT_TREE="$co"; PT_BRANCH="$br"
}
part_target() {
  local plan="$1" root="$2" rec="${3:-}" top br wb co
  PT_TREE=""; PT_BRANCH=""; PT_HEAD=""; PT_SAID=""
  if [ -n "$rec" ]; then part_target_row "$rec" "$root" && return 0; PT_TREE=""; PT_BRANCH=""; PT_HEAD=""; fi
  wb="$(plan_working_branch "$plan")"
  top="$(git -C "$PWD" rev-parse --show-toplevel 2>/dev/null)" && top="$(cd "$top" 2>/dev/null && pwd -P)" || top=""
  br=""; [ -z "$top" ] || br="$(git -C "$top" symbolic-ref --short -q HEAD 2>/dev/null)" || br=""
  if [ -n "$br" ] && [ "$br" != "$wb" ] && { _wt_branch_protected "$br"; [ $? -eq 1 ]; }; then
    PT_TREE="$top"; PT_BRANCH="$br"
    PT_HEAD="$(git -C "$top" rev-parse --verify -q HEAD 2>/dev/null)" || PT_HEAD=""
    [ -n "$PT_HEAD" ] || PT_SAID="$br in $top names no commit"
    return 0
  fi
  PT_BRANCH="$wb"
  PT_HEAD="$(proof_branch_head "$plan" "$root")" || PT_HEAD=""
  [ -n "$PT_HEAD" ] || PT_SAID="the plan's working-branch ${wb:-(none named)} names no commit in $root"
  co="$(worktree_checkout_of "$root" "$wb")" && PT_TREE="$co" || PT_TREE="$root"
}
# part_land <kind> <part> <message> <reflog words> <tmp dir holding new> -> the file committed on PT_BRANCH at PT_HEAD,
# the branch moved, and a `published` line with the part and by= (no row=: a part is no landing). <tmp dir> is removed.
# Every refusal exits before the move.
part_land() {
  local why
  why="$(line_reviews_checkout "$PT_TREE" "$PT_BRANCH")"
  if [ -n "$why" ]; then
    rm -rf "$5"; die "REFUSED — $why; nothing was rendered."; exit 2
  fi
  if ! line_reviews_commit "$PT_TREE" "$PT_HEAD" "$5/new" "$3"; then
    rm -rf "$5"; die "REFUSED — on $PT_BRANCH: $LINE_RV_SAID; nothing was rendered."; exit 2
  fi
  rm -rf "$5"
  if ! line_reviews_move "$PT_TREE" "$PT_BRANCH" "$LINE_RV_COMMIT" "$PT_HEAD" "$4"; then
    die "REFUSED — $PT_BRANCH could not be moved from ${PT_HEAD:0:12} to ${LINE_RV_COMMIT:0:12}; nothing was published."
    exit 2
  fi
  if ! line_published_event "$PV_PLAN" "part=$2" "commit=$LINE_RV_COMMIT" "branch=$PT_BRANCH" "tree=$PT_TREE" "by=$PV_ID"; then
    die "REFUSED — $PT_BRANCH moved to ${LINE_RV_COMMIT:0:12}, and the run's log could not be written: append ev=published|part=$2|commit=$LINE_RV_COMMIT|branch=$PT_BRANCH|tree=$PT_TREE|by=$PV_ID to $(line_log "$PV_PLAN" 2>/dev/null || printf 'the log')."
    exit 1
  fi
}
poker_verb_reviews_part() {
  local row kind status head ah tmp call="bash $HOOK_DIR/session-poker.sh"
  if ! plan_verb_id_ok "$PV_ID"; then
    die "REFUSED — '$(clean "$PV_ID")' is not one row id; nothing was rendered."
    exit 1
  fi
  plan_verb_open reviews-part
  if ! bionic_need line.sh line_reviews_state \
     || ! declare -F proof_branch_head >/dev/null 2>&1; then
    die "REFUSED — the renderer (lib/line.sh) or the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; nothing was rendered."
    exit 2
  fi
  row="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v id="$PV_ID" '$1 == id { print; exit }')"
  if [ -z "$row" ]; then
    die "REFUSED — the ## Tasks table of $PV_PLAN carries no row $PV_ID; nothing was rendered."
    exit 2
  fi
  kind="$(units_field "$row" kind)"; status="$(units_field "$row" status)"
  if [ "$kind" != integrate ]; then
    die "REFUSED — $PV_ID is a $(clean "$kind") row, and the integrate row renders the entry's reviews before its pull request; nothing was rendered."
    exit 2
  fi
  case "$status" in
    pending|active) : ;;
    *) die "REFUSED — $PV_ID reads $(clean "$status"), and the part is rendered before the integrate row lands; nothing was rendered."; exit 2 ;;
  esac
  if units_order "$PV_PLAN" >/dev/null 2>&1; then
    ah="$(proof_approved_head "$PV_PLAN" release 2>/dev/null)" || ah=""
    if [ -z "$ah" ]; then
      die "REFUSED — the plan is in the release order and no approved: release line names a head, so the release reply's waivers may still come and the part would miss them; render it after the reply: $call reviews-part $PV_ID. Nothing was rendered."
      exit 2
    fi
  fi
  part_target "$PV_PLAN" "$PV_REPO"; head="$PT_HEAD"
  if [ -z "$head" ]; then
    die "REFUSED — $PT_SAID; nothing was rendered."
    exit 2
  fi
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/reviews-part.XXXXXX")" || { die "REFUSED — no temporary directory; nothing was rendered."; exit 2; }
  if ! line_reviews_state "$PV_PLAN" "$PT_TREE" "$head" "$PT_BRANCH" "$tmp/new"; then
    rm -rf "$tmp"; die "REFUSED — the part cannot be rendered: $LINE_RV_SAID. Nothing was rendered."; exit 2
  fi
  case "$LINE_RV_STATE" in
    none) rm -rf "$tmp"; say "reviews-part — nothing to render: $LINE_RV_SAID."; exit 0 ;;
    listed) rm -rf "$tmp"
      say "reviews-part — the $LINE_RV_VER entry's ### The reviews on $PT_BRANCH already lists the plan's $LINE_RV_N review and waiver lines; nothing was made."
      exit 0 ;;
  esac
  part_land integrate reviews "line: the $LINE_RV_VER entry's reviews, rendered from the plan before the pull request" \
    "reviews-part: $PV_ID" "$tmp"
  say "reviews-part — $LINE_RV_N review and waiver lines rendered under ### The reviews of the $LINE_RV_VER entry, committed ${LINE_RV_COMMIT:0:12} on $PT_BRANCH in $PT_TREE; open the pull request from the working branch once it carries it."
  exit 0
}

# publish pushes the bound run's working branch to `origin`, opens its pull request against the integration branch
# with gh, and records `part=pr url= branch= commit= base= by=publish` in the run's log (`reader <plan> pr`).
# The consent is the release approval at the working head: refused, exit 1, nothing pushed. A refused summary exits 2
# before the push. A request the log holds at this head, branch and base exits 0; at a new head the branch is pushed
# and the request kept, a new event at the same address.
# A failed outward act (no origin, no gh, a push or request refused) exits 4, records no request, and opens the ask
# `pr:<working branch>` with the cause; a later success closes it. Nothing forces a push or sets an upstream.
# Its host calls are publish_gh and publish_push, as the `host-account:` account: one token, asked once, in no argv.
PUBLISH_EXIT_OUTWARD=4
publish_failed() {  # <working branch> <head> <what failed> <cause> -> the ask opened, the failure said, exit 4
  local key cause
  key="$(line_ask_key pr "$1")"
  cause="$(printf '%s' "$4" | tr '\n\r\t|' '    ' | sed 's/  */ /g; s/^ //; s/ $//')"
  proof_owed open "$key" "publish: the pull request" "publish of $1 at ${2:0:12} failed: $3: ${cause:-no cause given}"
  die "FAILED — $3: ${cause:-no cause given}. No pull request was recorded; the ask $key waits on the user. Run again once it is mended: bash $HOOK_DIR/session-poker.sh publish"
  exit "$PUBLISH_EXIT_OUTWARD"
}
PUB_TOKEN=""
publish_gh() {
  if [ -n "$PUB_TOKEN" ]; then GH_TOKEN="$PUB_TOKEN" GH_PROMPT_DISABLED=1 gh "$@"; else GH_PROMPT_DISABLED=1 gh "$@"; fi
}
publish_push() {
  (
    if [ -n "$PUB_TOKEN" ]; then
      n="${GIT_CONFIG_COUNT:-0}"
      export BIONIC_PUSH_TOKEN="$PUB_TOKEN" "GIT_CONFIG_KEY_$n=credential.https://github.com.helper" "GIT_CONFIG_VALUE_$n=" \
        "GIT_CONFIG_KEY_$((n + 1))=credential.https://github.com.helper" GIT_CONFIG_COUNT="$((n + 2))" \
        "GIT_CONFIG_VALUE_$((n + 1))=!f() { if [ \"\$1\" = get ]; then printf 'username=x-access-token\\npassword=%s\\n' \"\$BIONIC_PUSH_TOKEN\"; fi; }; f"
    fi
    GIT_TERMINAL_PROMPT=0 git -C "$PV_REPO" push --quiet origin "$1:refs/heads/$2" 2>&1 >/dev/null
  )
}
publish_account() {
  local acct url ef err
  acct="$(config_value "$PV_REPO" host-account "" 2>/dev/null)"
  [ -n "$acct" ] || return 0
  url="$(git -C "$PV_REPO" remote get-url --push origin 2>/dev/null)"
  case "$url" in
    https://github.com/*|https://*@github.com/*) ;;
    *) die "REFUSED — the project names host-account: $acct, and origin's push address ${url:-(none)} is not https://github.com/, so a push as $acct cannot be steered. Nothing was pushed and no pull request was opened. Point origin at its https address, or take host-account: out of .bionic/config.yaml, then run again: bash $HOOK_DIR/session-poker.sh publish"
       exit 2 ;;
  esac
  ef="$(mktemp "${TMPDIR:-/tmp}/publish.XXXXXX")" || ef=/dev/null
  PUB_TOKEN="$(GH_TOKEN="" GITHUB_TOKEN="" publish_gh auth token --user "$acct" 2> "$ef" < /dev/null)" || PUB_TOKEN=""
  err="$(cat "$ef" 2>/dev/null)"; [ "$ef" = /dev/null ] || rm -f "$ef"
  if [ -z "$PUB_TOKEN" ]; then
    die "REFUSED — the project names host-account: $acct, and gh gave no token for it: ${err:-no cause given}. Nothing was pushed and no pull request was opened. Sign it in with gh auth login, or mend host-account: in .bionic/config.yaml, then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
}
poker_verb_publish() {
  local wb base head ah pr pr_url="" pr_commit="" pr_branch="" pr_base="" rc out err url body=""
  plan_verb_open publish
  if bionic_need plan-read.sh plan_shape_faults && out="$(plan_shape_faults "$PV_PLAN")"; then
    die "REFUSED — the plan breaks the rules its write is held to, so nothing was pushed:"$'\n'"${out//$'\t'/: }"$'\n'"Repair each part named, then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  if ! _line_load_proof || ! declare -F proof_approved_head >/dev/null 2>&1 || ! _proof_reader_load \
     || ! declare -F reader_q_pr >/dev/null 2>&1; then
    die "REFUSED — the proof record (lib/proof.sh) or the reader (lib/reader.sh) cannot be loaded from $BIONIC_LIB; nothing was pushed. Fix: reinstall the plugin (claude plugin install bionic@bionic), then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  wb="$(plan_working_branch "$PV_PLAN")"; base="$(plan_integration_branch "$PV_PLAN")"
  if [ -z "$wb" ]; then
    die "REFUSED — the plan's header names no working-branch:, and publish opens the working branch's request against the integration branch. Nothing was pushed. Add it to the header, then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  if [ -z "$base" ]; then
    die "REFUSED — the plan's header names no integration-branch:, and publish opens the working branch's request against the integration branch. Nothing was pushed. Add it to the header, then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  head="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || head=""
  if [ -z "$head" ]; then
    die "REFUSED — the working branch $wb names no commit in $PV_REPO; nothing was pushed. Commit the work on it, then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  # The consent, first: nothing below it runs without the approval at this head.
  ah="$(proof_approved_head "$PV_PLAN" release 2>/dev/null)"; rc=$?
  if [ "$rc" -eq 2 ]; then
    die "REFUSED — the run's facts could not be read, so the release approval is not known; nothing was pushed. Run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  if [ -z "$ah" ]; then
    die "REFUSED — publish leaves the machine at the head the user approved for release, and no approved: release line names a head; the user's word for the working head ${head:0:12} is recorded with bash $HOOK_DIR/session-poker.sh approve release '<reply>'. Nothing was pushed and no pull request was opened."
    exit 1
  fi
  if ! cur8_release_holds "$ah" "$head"; then
    die "REFUSED — publish leaves the machine at the head the user approved for release: the working head ${head:0:12} is not the approved head ${ah:0:12}, and a commit past it is code or a release-set file. Have the user approve this head, recorded with bash $HOOK_DIR/session-poker.sh approve release '<reply>'. Nothing was pushed and no pull request was opened."
    exit 1
  fi
  pr="$(_proof_ask "$PV_PLAN" reader_q_pr "$PV_PLAN")"; rc=$?
  if [ "$rc" -gt 1 ]; then
    die "REFUSED — the run's facts could not be read, so whether its request is open is not known; nothing was pushed. Run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  if [ "$rc" -eq 0 ]; then
    pr_url="$(printf '%s\n' "$pr" | sed -n 's/^url=//p')"; pr_commit="$(printf '%s\n' "$pr" | sed -n 's/^commit=//p')"
    pr_branch="$(printf '%s\n' "$pr" | sed -n 's/^branch=//p')"; pr_base="$(printf '%s\n' "$pr" | sed -n 's/^base=//p')"
    [ "$pr_branch" = "$wb" ] && [ "$pr_base" = "$base" ] && [ -n "$pr_url" ] || pr_url=""
  fi
  if [ -n "$pr_url" ] && [ "$pr_commit" = "$head" ]; then
    say "publish — the pull request $pr_url already carries $wb at ${head:0:12} against $base; nothing was pushed or opened."
    exit 0
  fi
  if [ -z "$pr_url" ] && ! body="$(pr_body "$PV_PLAN" "$(docs_root "$PV_REPO")" "$PV_REPO")"; then
    die "REFUSED — $body. Nothing was pushed and no pull request was opened; mend it, then run again: bash $HOOK_DIR/session-poker.sh publish"
    exit 2
  fi
  git -C "$PV_REPO" remote get-url origin >/dev/null 2>&1 \
    || publish_failed "$wb" "$head" "no remote named origin in $PV_REPO" "add the project's remote as origin"
  publish_account
  err="$(publish_push "$head" "$wb")" \
    || publish_failed "$wb" "$head" "the push of $wb to origin" "$err"
  if [ -z "$pr_url" ]; then
    pr_url="$(cd "$PV_REPO" && publish_gh pr list --head "$wb" --base "$base" --state open --json url --jq '.[0].url // empty' < /dev/null 2>/dev/null)" || pr_url=""
    case "$pr_url" in http://*|https://*) ;; *) pr_url="" ;; esac
  fi
  url="$pr_url"
  if [ -z "$url" ]; then
    command -v gh >/dev/null 2>&1 || publish_failed "$wb" "$head" "the pull request against $base" "gh, the host's command line tool, is not on the PATH"
    err="$(mktemp "${TMPDIR:-/tmp}/publish.XXXXXX")" || publish_failed "$wb" "$head" "the pull request against $base" "no temporary file for gh's errors"
    out="$(cd "$PV_REPO" && publish_gh pr create --base "$base" --head "$wb" --title "$(pr_title "$PV_PLAN" "$PV_REPO")" --body "$body" < /dev/null 2> "$err")"; rc=$?
    if [ "$rc" -ne 0 ]; then
      out="$(cat "$err")"; rm -f "$err"
      publish_failed "$wb" "$head" "the pull request against $base (gh exited $rc)" "$out"
    fi
    rm -f "$err"
    url="$(printf '%s\n' "$out" | /usr/bin/grep -E '^https?://' | tail -1)"
    [ -n "$url" ] || publish_failed "$wb" "$head" "the pull request against $base" "gh answered no address: $out"
  fi
  if ! line_published_event "$PV_PLAN" part=pr "url=$url" "branch=$wb" "commit=$head" "base=$base" by=publish; then
    die "REFUSED — $wb at ${head:0:12} is on origin and its pull request is $url, and the run's log could not be written: append ev=published|part=pr|url=$url|branch=$wb|commit=$head|base=$base|by=publish to $(line_log "$PV_PLAN" 2>/dev/null || printf 'the log'). Fix: once the log takes a line, append it, or run again: bash $HOOK_DIR/session-poker.sh publish."
    exit 1
  fi
  proof_owed close "$(line_ask_key pr "$wb")" publish
  if [ -n "$pr_url" ]; then
    say "publish — $wb at ${head:0:12} pushed to origin; the pull request $url carries it against $base."
  else
    say "publish — $wb at ${head:0:12} pushed to origin; pull request $url opened against $base."
  fi
  exit 0
}

# The request's body is seven sections in order. Summary, What changed and Upgrade notes are the orchestrator's, in
# `pr-summary.md` beside the run's log; Testing, Review, Known limits and Decision records are printed by `pr-facts`:
#   Testing           the whole regression that stands for the head (`proof_stands`: its landings since, its suites
#                     green of those it ran), or none, and the Test design's criteria
#                     discharged of all (`reader_cells`)
#   Review            each question's newest review proof or waiver
#   Known limits      each open deferral's stated sentence (`known_limits_part`)
#   Decision records  each ADR whose `wave:` is the run's (`decisions_all`)
# A count is written `<n> of <m>`: publish refuses a summary stating a count the facts do not, one with a written
# section missing or empty, and one with a heading of its own. The title is `<project> <release>: <the plan's title>`,
# the plan's first heading with its run's name and any such prefix taken off.
PR_WRITTEN='Summary|What changed|Upgrade notes'
pr_facts() {  # <plan> <docs root> <tree> -> the four fact sections; rc 2, nothing printed, when the run's facts cannot be read
  local plan="$1" vd cells rv kl slug adr rc t c st sst sf sn
  { _line_load_proof && _proof_reader_load; } >/dev/null 2>&1 || return 2
  vd="$(reader_q_verdicts "$plan" regression)" && rv="$(reader_q_reviews "$plan")" && slug="$(proof_plan_slug "$plan")" \
    || return 2
  cells="$(reader_cells "$plan")"; rc=$?; [ "$rc" -le 1 ] || return 2
  kl="$(known_limits_part "$plan"; rc=$?; [ "$rc" -ne 1 ] || printf -- '- %s, deferred, states no sentence.\n' "$KL_UNSTATED"; exit "$rc")"
  [ "$?" -ne 2 ] || return 2
  st="$(proof_stands "$plan" "$3" 2>/dev/null)" || return 2
  IFS=$'\t' read -r sst sf sn _ <<PR_STANDS
$st
PR_STANDS
  case "$sst" in
    covered|red)
      t="$(printf '%s\n' "$vd" | awk -F'|' -v f="$sf" -v st="$sst" -v k="$sn" "$_READER_AWK"'
        line_kv("commit") == f { s = line_kv("suite"); if (!(s in w)) n++; w[s] = line_kv("result") }
        END { for (s in w) if (w[s] == "green") g++
              printf "- The whole regression at `%s`%s: ", substr(f, 1, 12), (k > 0 ? ", " k (k == 1 ? " landing" : " landings") " since" : "")
              if (n) printf "%d of %d suites green.\n", g, n
              else printf "its proof %s, no suite verdicts recorded.\n", (st == "red" ? "failed" : "passed") }')" ;;
    *) t="- No whole regression is recorded for this head." ;;
  esac
  [ -z "$cells" ] || t="$t"$'\n'"$(printf '%s\n' "$cells" | awk -F'\037' '{ n++; if ($2 == "discharged") d++ } END { printf "- %d of %d criteria discharged.", d, n }')"
  rv="$(printf '%s\n' "$rv" | awk -F'|' "$_READER_AWK"'
    { q = line_kv("question"); if (q == "") next; if (!(q in r)) o[++n] = q
      r[q] = (ev() == "waiver") ? "waived" : line_kv("result") " by " line_kv("reader") ", " line_kv("evidence") }
    END { if (!n) print "- No review is recorded."; for (i = 1; i <= n; i++) print "- " o[i] ": " r[o[i]] }')"
  adr="$(decisions_all "$2" | awk -v s="$slug ADR-" 'index($0, s) == 1 { print "- " substr($0, length(s) - 3); f = 1 } END { if (!f) print "- None written." }')"
  c="$(printf '%s\n' "$kl" | /usr/bin/grep '^- ')" || c="- None deferred."
  printf '## Testing\n\n%s\n\n## Review\n\n%s\n\n## Known limits\n\n%s\n\n## Decision records\n\n%s\n' "$t" "$rv" "$c" "$adr"
}
# pr_body <plan> <docs root> <tree> -> the request's body: the summary's three written sections in their order, then the
# facts; rc 1, printing only the fault, when the summary is refused or the facts cannot be read
pr_body() {
  local sum facts out c
  sum="$(reader_log "$1" 2>/dev/null)" && sum="${sum%/*}/pr-summary.md" && facts="$(pr_facts "$1" "$2" "$3")" \
    || { printf "the run's facts could not be read"; return 1; }
  [ -f "$sum" ] || { printf 'there is no summary at %s: write its ## Summary, ## What changed and ## Upgrade notes, the facts read with pr-facts' "$sum"; return 1; }
  out="$(awk -v parts="$PR_WRITTEN" '
    BEGIN { n = split(parts, p, "|"); for (i = 1; i <= n; i++) want[p[i]] = 1 }
    /^## / { h = substr($0, 4); if (!(h in want)) { bad = h; exit } cur = h; next }
    cur != "" { t[cur] = t[cur] $0 "\n"; if ($0 ~ /[^[:space:]]/) full[cur] = 1 }
    END { if (bad != "") { print "its heading ## " bad " is none of the three written sections"; exit 1 }
          for (i = 1; i <= n; i++) if (!full[p[i]]) { print "its section ## " p[i] " is empty or missing"; exit 1 }
          for (i = 1; i <= n; i++) { b = t[p[i]]; sub(/^\n+/, "", b); sub(/\n+$/, "", b); printf "## %s\n\n%s\n\n", p[i], b } }' "$sum")" \
    || { printf 'the summary %s is refused: %s' "$sum" "$out"; return 1; }
  c="$(comm -23 <(printf '%s\n' "$out" | /usr/bin/grep -oE '[0-9]+ of [0-9]+' | sort -u) \
                <(printf '%s\n' "$facts" | /usr/bin/grep -oE '[0-9]+ of [0-9]+' | sort -u) | head -1)"
  [ -z "$c" ] || { printf "the summary %s states '%s', a count the facts pr-facts prints do not state" "$sum" "$c"; return 1; }
  printf '%s\n%s\n' "$out" "$facts"
}
pr_title() {  # <plan> <project root> -> `<project> <release>: <the plan's title>`
  local proj="${2##*/}" ver slug t
  ver="$(plan_frontmatter_get "$1" release)"; slug="$(proof_plan_slug "$1")"
  t="$(awk 'NR == 1 && $0 == "---" { fm = 1; next } fm && $0 == "---" { fm = 0; next } !fm && /^# / { print substr($0, 3); exit }' "$1")"
  t="${t#"$slug — "}"; t="${t#"$proj${ver:+ $ver}: "}"
  printf '%s%s: %s' "$proj" "${ver:+ $ver}" "${t:-$slug}"
}
poker_verb_pr_facts() {
  local out
  plan_verb_open pr-facts
  if ! out="$(pr_facts "$PV_PLAN" "$(docs_root "$PV_REPO")" "$PV_REPO")"; then
    die "REFUSED — the run's facts, or the reader (lib/reader.sh) that reads them, could not be had from $BIONIC_LIB; nothing was printed. Run again: bash $HOOK_DIR/session-poker.sh pr-facts"
    exit 2
  fi
  printf '%s\n' "$out"
  exit 0
}

# known-limits-part <row> renders `### Known limits` from the open deferrals (`proof_findings_owed` rating `defer`),
# one bullet each, its stated sentence (`proof_finding_stated`), in the order deferred: the release check's own
# reading (`lim_check`). A written section is kept whole and the bullets it lacks are appended (`known_limits_new`).
# Committed through `part_target` and `part_land`;
# the landing record gains `ev=<row kind>|row=<row>|part=known-limits|commit=<c>|branch=<b>|tree=<t>`. The entry's
# own rows render it (the doc row and the integrate row, pending or active). A deferral with no sentence is refused,
# naming the verb that states it. Nothing owed, or already rendered: exit 0.
KL_UNSTATED=""
known_limits_part() {  # <plan> -> the part, heading to its closing blank line; nothing when no deferral is owed.
  # rc 1, KL_UNSTATED naming it, at the first open deferral that states no sentence; rc 2 when the run's facts cannot
  # be read.
  local plan="$1" id s r p t st n=0 body="" owed
  KL_UNSTATED=""
  owed="$(proof_findings_owed "$plan" 2>/dev/null)" || return 2
  while read -r id s r p t; do
    [ "$p" = defer ] || continue
    st="$(proof_finding_stated "$plan" "$id")"; [ "$?" -ne 2 ] || return 2
    if [ -z "$st" ] || [ "$st" = - ]; then KL_UNSTATED="$id"; return 1; fi
    body="${body}- ${st}"$'\n'; n=$((n + 1))
  done <<KL_OWED
$owed
KL_OWED
  [ "$n" -gt 0 ] || return 0
  printf '### Known limits\n\n%s\n\n%s\n' \
    "Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered." "$body"
}
# known_limits_new <dir> <version> -> <dir>/new: the written section kept whole, the part's bullets it lacks (folded as
# the check folds) appended; an entry with none gets the part. rc 2 when the fold cannot run.
known_limits_new() {
  local d="$1" v="$2" have kl b f add=""
  have="$(awk -v v="## $v " '
    /^## / { inb = (index($0, v) == 1); inp = 0; next }
    inb && /^### / { t = $0; sub(/[[:space:]]+$/, "", t); inp = (t == "### Known limits"); next }
    inp' "$d/old")"
  if [ -z "$have" ]; then line_entry_part "$d/old" "$v" "$d/part" 'Known limits' 'The landing numbers' > "$d/new"; return 0; fi
  kl="$(deferral_fold "$have")" || return 2
  while IFS= read -r b; do
    case "$b" in '- '*) ;; *) continue ;; esac
    f="$(deferral_fold "${b#- }")" || return 2
    case "$kl" in *"$f"*) ;; *) add="$add$b"$'\n' ;; esac
  done < "$d/part"
  if [ -z "$add" ]; then cp "$d/old" "$d/new"; return 0; fi
  { printf '### Known limits\n%s\n' "$have"
    case "$(printf '%s\n' "$have" | tail -1)" in '- '*) ;; *) echo ;; esac
    printf '%s\n' "$add"
  } > "$d/part2"
  line_entry_part "$d/old" "$v" "$d/part2" 'Known limits' 'The landing numbers' > "$d/new"
}
poker_verb_known_limits_part() {
  local row kind status head ver tmp n call="bash $HOOK_DIR/session-poker.sh"
  if ! plan_verb_id_ok "$PV_ID"; then
    die "REFUSED — '$(clean "$PV_ID")' is not one row id; nothing was rendered."
    exit 1
  fi
  plan_verb_open known-limits-part
  if ! bionic_need line.sh line_reviews_commit \
     || ! _line_load_proof || ! declare -F proof_findings_owed >/dev/null 2>&1; then
    die "REFUSED — the renderer (lib/line.sh) or the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; nothing was rendered."
    exit 2
  fi
  row="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v id="$PV_ID" '$1 == id { print; exit }')"
  if [ -z "$row" ]; then
    die "REFUSED — the ## Tasks table of $PV_PLAN carries no row $PV_ID; nothing was rendered."
    exit 2
  fi
  kind="$(units_field "$row" kind)"; status="$(units_field "$row" status)"
  case "$kind" in
    doc|integrate) : ;;
    *) die "REFUSED — $PV_ID is a $(clean "$kind") row, and the entry's Known limits are rendered by the row that writes the entry or carries it (doc or integrate); nothing was rendered."
       exit 2 ;;
  esac
  case "$status" in
    pending|active) : ;;
    *) die "REFUSED — $PV_ID reads $(clean "$status"), and the part is rendered before its row lands; nothing was rendered."; exit 2 ;;
  esac
  ver="$(plan_frontmatter_get "$PV_PLAN" release)"
  if [ -z "$ver" ]; then
    say "known-limits-part — nothing to render: the plan names no release:."
    exit 0
  fi
  part_target "$PV_PLAN" "$PV_REPO" "$row"; head="$PT_HEAD"
  if [ -z "$head" ]; then
    die "REFUSED — $PT_SAID; nothing was rendered."
    exit 2
  fi
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/known-limits-part.XXXXXX")" || { die "REFUSED — no temporary directory; nothing was rendered."; exit 2; }
  known_limits_part "$PV_PLAN" > "$tmp/part"; n=$?
  if [ "$n" -eq 2 ]; then
    rm -rf "$tmp"
    die "REFUSED — the run's facts could not be read, so its deferrals are not known; nothing was rendered. Run again: $call known-limits-part $PV_ID"
    exit 2
  elif [ "$n" -ne 0 ]; then
    rm -rf "$tmp"
    die "REFUSED — $(clean "$KL_UNSTATED") is deferred with no stated sentence, and the release check refuses a deferral with none: state it on the person's words, bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$KL_UNSTATED") defer '<their words>' '<why>' '<sentence>', then render again. Nothing was rendered."
    exit 2
  fi
  n="$(/usr/bin/grep -c '^- ' "$tmp/part" | tr -d ' ')"
  if [ "${n:-0}" -eq 0 ]; then
    rm -rf "$tmp"; say "known-limits-part — nothing to render: the plan owes no deferral."
    exit 0
  fi
  if ! git -C "$PT_TREE" show "${head}:CHANGELOG.md" > "$tmp/old" 2>/dev/null || ! /usr/bin/grep -q "^## ${ver} " "$tmp/old"; then
    rm -rf "$tmp"
    die "REFUSED — CHANGELOG.md on $PT_BRANCH holds no ## $ver entry for the plan's $n deferred sentences; write the entry, then render. Nothing was rendered."
    exit 2
  fi
  known_limits_new "$tmp" "$ver" || { rm -rf "$tmp"; die "REFUSED — jq is needed to read the written Known limits; nothing was rendered; needs: the person — jq on the path."; exit 2; }
  if cmp -s "$tmp/old" "$tmp/new"; then
    rm -rf "$tmp"
    say "known-limits-part — the $ver entry's ### Known limits on $PT_BRANCH already lists the plan's $n deferred sentences; nothing was made."
    exit 0
  fi
  part_land "$kind" known-limits "line: the $ver entry's Known limits, rendered from the plan's deferrals" \
    "known-limits-part: $PV_ID" "$tmp"
  say "known-limits-part — $n deferred sentences rendered under ### Known limits of the $ver entry, committed ${LINE_RV_COMMIT:0:12} on $PT_BRANCH in $PT_TREE."
  exit 0
}

# release-note [--at <commit>] [--on <instant>] [<plan>] prints the entry's `### The landing numbers` block: one line
# naming the head and the instant, then `landing_report`'s line and rows in a fence, folded over the lines written at
# or before the instant (a line with none is kept), so a block renders the same whenever it is rendered again. The
# head is the working branch's (`proof_branch_head`), else the checkout's, or --at's; the instant now, or --on's. The
# release check renders it again and holds the entry to it.
  poker_verb_release_note() {
    local at="" on="" arg="" plan root head body
    local use="release-note takes --at <commit> and --on <YYYY-MM-DDTHH:MM:SSZ> at most once each, and at most one plan."
    while [ $# -gt 0 ]; do
      case "$1" in
        --at) { [ $# -ge 2 ] && [ -z "$at" ]; } || usage "$use"; at="$2"; shift ;;
        --on) { [ $# -ge 2 ] && [ -z "$on" ]; } || usage "$use"; on="$2"; shift ;;
        -*) usage "$use" ;;
        *) [ -z "$arg" ] || usage "$use"; arg="$1" ;;
      esac
      shift
    done
    case "${on:-2000-01-01T00:00:00Z}" in
      [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) : ;;
      *) usage "$use" ;;
    esac
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    if [ -n "$arg" ]; then
      plan="$(docs_path "$REPO_REAL" "$arg")"
      if [ ! -f "$plan" ] || [ -L "$plan" ]; then
        die "REFUSED — no plan file at $arg; name the plan whose landings the release describes."
        exit 2
      fi
    else
      SESSION_ID="$(session_id)" || SESSION_ID=""
      if [ -z "$SESSION_ID" ]; then
        die "REFUSED — no session key, and no plan named; a release note without an operand is for THIS session's run."
        exit 3
      fi
      resolve_run "$REPO_REAL" "$SESSION_ID"
      plan="$POKER_RUN_PLAN"
      if [ -z "$plan" ] || [ ! -f "$plan" ]; then
        die "REFUSED — this session has no run to render; bind its plan first, or name it: release-note <plan>."
        exit 2
      fi
    fi
    root="$(cd "$(project_root "${plan%/*}")" 2>/dev/null && pwd -P)"
    [ -n "$root" ] || root="$REPO_REAL"
    if [ -n "$at" ]; then head="$(git -C "$REPO_REAL" rev-parse --verify -q "$at^{commit}" 2>/dev/null)"
    else head="$(proof_branch_head "$plan" "$root")" || head="$(git -C "$REPO_REAL" rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)"
    fi
    if [ -z "$head" ]; then
      die "REFUSED — ${at:-the working head} names no commit in $REPO_REAL; name the head the entry is written at."
      exit 2
    fi
    [ -n "$on" ] || on="$(iso_now)"
    body="$(landing_report "$plan" "$root" yes "$on")"
    printf '### The landing numbers\n\n`landing-report --rows` at %s on %s:\n\n```\n%s\n```\n' "$head" "$on" "$body"
    exit 0
  }
