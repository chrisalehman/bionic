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
#   - a row that owes a registration has it (walk, review proof naming the record);
#   - the working head reads as a commit;
#   - no ruling for the row's writer is unread.
deliver_check() {
  local row kind files wt status art docs drel abs real rel e n=0 cands="" call fix wb head sid roster rulings live lrc pl
  call="bash $HOOK_DIR/session-poker.sh"
  poker_need proof.sh proof_branch_head tick; poker_need plan-read.sh plan_walk_rows tick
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
  # A row that owes a registration lands on it, never on its file standing. RL_WALK names a walk row's record: a walk
  # is known by `plan_walk_rows` alone, whatever its record is named.
  if plan_walk_rows "$PV_PLAN" 2>/dev/null | awk -v id="$PV_ID" '$0 == id { f = 1 } END { exit !f }'; then RL_WALK="$rel"; fi
  if [ "$kind" = review ] || [ -n "$RL_WALK" ]; then
    pl="$(proof_lines "$PV_PLAN")" || poker_fold_unread tick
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
  if [ -n "$RL_WALK" ]; then
    if [ -z "$(printf '%s\n' "$pl" | awk -v rec="$RL_WALK" "$(proof_awk)"'
        proof_fields($0) && PROOF_KIND == "walk" && PROOF_EVIDENCE == rec { print "y"; exit }')" ]; then
      die "REFUSED — $PV_ID is the walk row and no walk proof names its record $RL_WALK; register the walk: $call proof-add walk $RL_WALK, and the next tick lands it."
      exit 2
    fi
    e="$( . "$BIONIC_LIB/walls.sh" >/dev/null 2>&1 && matrix_load "$PV_PLAN" >/dev/null 2>&1 && printf 'ok\n%s' "$MATRIX_CELLS" )"
    [ -n "$e" ] || poker_unread "the plan's criteria" "proof-add walk $RL_WALK"
    e="${e#ok}"
    if [ -n "$e" ] && [[ "$e" != *$'\037'discharged$'\037'* ]]; then
      die "REFUSED — $PV_ID registers $RL_WALK, and every criterion of the plan still reads pending; record a verdict table that confirms one criterion, then register it again: $call proof-add walk $RL_WALK, and the next tick lands it."
      exit 2
    fi
  fi
  # A check task waits on proven (`units_state`): its landing waits for a whole run's result at the working head.
  if [ "$kind" = test ] && ! units_proven "$PV_PLAN" "$PV_REPO" "$head"; then
    die "REFUSED — $PV_ID waits on proven: no whole run's proof stands at the working head ${head:0:12} (state ${UNITS_PROVEN_ST:-unread}); the follower brings it, or register a run: $call proof-add regression <its log>, and the next tick lands it."
    exit 2
  fi
  # An integrate row lands with the entry's reviews rendered: its pull request would never carry a part rendered
  # after it. Nothing to render holds nothing back.
  if [ "$kind" = integrate ]; then
    poker_need line.sh line_reviews_state tick
    line_reviews_state "$PV_PLAN" "$PV_REPO" "$head" "$wb" \
      || poker_unread "the reviews the release entry lists for $PV_ID, the integrate row ($LINE_RV_SAID)" tick
    if [ "$LINE_RV_STATE" = renders ]; then
      die "REFUSED — $PV_ID is the integrate row, and the $LINE_RV_VER entry's ### The reviews on $wb does not list the plan's $LINE_RV_N review and waiver lines, so its pull request would carry the entry without them; render them before the pull request: $call reviews-part $PV_ID; the next tick lands it."
      exit 2
    fi
  fi
  # An unread ruling holds the landing: a record row never commits, so this is its only gate. A ruling met here is
  # printed and stamped shown (`ruling_take_unread`), and the row lands at the next tick.
  sid="$(session_id)" || sid=""
  roster="$(roster_path "$PV_REPO" "$sid")"
  row_writer "$roster" "$PV_PLAN" "$PV_ID" "$(units_field "$row" agent)" || poker_unloaded "lib/line.sh, which reads the row's writer," tick
  if [ -n "$sid" ] && declare -F ruling_take_unread >/dev/null 2>&1 \
     && rulings="$(ruling_take_unread "$roster" "$ROW_WRITER" deliver)" && [ -n "$rulings" ]; then
    die "REFUSED — an orchestrator ruling for $(clean "$ROW_WRITER") is unread ($(printf '%s\n' "$rulings" | sed -n 's/^bionic ruling \([^ ]*\) .*/\1/p' | paste -sd, - | sed 's/,/, /g')); read it below, act on it; the next tick lands it."
    printf '%s\n' "$rulings" >&2
    exit 2
  fi
  RL_COMMIT="$head"; RL_AT="$(iso_now)"; RL_ARTIFACT="$art"
}

# landing_report (`landing-report [--rows]`) prints, from the reader's kept state and lists and the gate's request files,
# and decides nothing (the tick prints it outside its digest):
#
#   landings: queue=<n> hand=<n> git=<n> · ready-to-landed median=<m>m p75=<m>m max=<m>m · runs: green=<n> red=<n> none=<n> discarded=<n> red-then-green=<n> run=<n> absent=<n> reused=<n> · waited median=<s>s · killed=<n>
#
# and with rows `parts: queued median=<m>m p75=<m>m · gate … · suites … · rework …`, then one line per landed row in
# the record's order, each counted run carrying promised= or actual= under it (`-` for a missing field; ratio `-`
# then or over a promise of 0):
#
#   <row> <kind> ready=<ISO|-> landed=<ISO> minutes=<m|-> runs=<n> queued= gate= suites= rework= width=<J|-> held-by=<row>/<suite>:<m>m,…|- test-wait room=<s>s|- run=<s>s|-
#     <suite> <result> promised=<s>s|- actual=<s>s|- ratio=<actual over promised, %.2f>|-
#
# The wait splits a queue landing's window (the row's first `ready` since it last landed, to its `published`; %.1f
# minutes); each second goes to the first part that holds it, so the four sum to minutes:
#   rework   each `returned` to the row's next `ready`
#   gate     in a check, a verdict's `asked=` to its `admitted=` (its `at=` when never admitted) while no suite of the
#            row runs
#   suites   the rest of each check, `check state=start` to its `stop`, `returned` or `published`: build, judgment and
#            publish are in it
#   queued   the rest
# A drainer's log reads the same: the fold opens a check at a `batch` holding the row, closes it at `drain state=stop`,
# and gives a batch's verdict to each of its rows. held-by: each run of another row, `admitted=` to `at=`, by the
# minutes it overlaps the gate, over every run the lines hold when the report is drawn, the landing keeping only its gate's
# spans; an `ev=run` is never named. width is the last numeric `width=` on the row's verdicts. A
# hand or git landing prints `-` for all.
#
# test-wait: the row's writers' test runs, each an `ev=run` line booked.sh wrote with its agent=, asked=, admitted= and
# ended=, credited to the row whose `dispatch` last named that agent. room sums admitted less asked (ended less asked
# for a run never admitted), run sums ended less admitted; `-` with no timed run. Only the log is read: the gate's
# request files are pruned after a day.
#
# Ready-to-landed: each row's newest queue landing, its `published` less its first `ready`; median and p75 interpolate
# linearly, 0 when empty. Runs count verdicts by result, a row's at its own commits since it last landed: a `probe=`
# verdict, or one at a commit the row never made ready or built, counts nowhere. Red-then-green: a red then a green for
# one row, commit and suite, no `ready` between. run= counts `ev=run` lines. absent= and reused= add nothing to runs=,
# width= or promise lines. Waited median: the rows' queued and gate time. Killed: a gate request (`_gate_open`,
# lock-free) ended over 128, or admitted with a dead holder and no `ended`, under the project, asked at or after the
# first landing line. At an instant only the log's lines written by it, or naming no time, count. With landings and no
# line of the landing line's own it prints `landings: unmeasured — the landing record holds no line/v1 events`. A
# landing line lacking a field it needs is counted on one stderr line.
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
landing_unmeasured() {  # <plan or landing record> -> rc 0 when its run holds landings and none the line recorded
  local plan
  _lr_reader || return 1
  plan="$(_lr_plan "$1")" || return 1
  [ "$(reader_kept_read "$plan" state '
    $1 == "pub" { if (line_kv("kind") ~ /^(record|close)?$/) l = 1; else m = 1 }
    $1 ~ /^(row|verdict|ret)$/ || $1 == "count" && line_kv("of") == "run" { m = 1 }
    END { if (l && !m) print "yes" }')" = yes ]
}
landing_report() {  # <plan or landing record> <project root> <rows yes|no> [instant] -> the line [and rows]; rc 0, 2 untold
  local plan="" out mal=""
  _lr_reader || { die "landing-report — the reader (lib/reader.sh) cannot be loaded from $BIONIC_LIB"; return 0; }
  plan="$(_lr_plan "$1")" || plan=""
  # Inside a command holding the bound run's fold, the report is derived once (`_proof_derive`).
  if [ -n "$plan" ] && [ -n "${POKER_HELD_RUN:-}" ] && [ "$plan" -ef "$POKER_HELD_RUN" ] && _proof_derive_ready "$POKER_HELD_RUN"; then
    out="$(_proof_derive landing_report "$POKER_HELD_RUN"$'\035'"$2"$'\035'"${4:-}" _lr_made "$POKER_HELD_RUN" "$2" "${4:-}")"
  else
    out="$(_lr_made "$plan" "$2" "${4:-}")"
  fi || [ $? != 2 ] || { line_untold >&2; return 2; }
  case "$out" in *$'\n#malformed '*) mal="${out##*$'\n#malformed '}"; out="${out%$'\n#malformed '*}" ;; esac
  [ "$3" = yes ] || out="${out%%$'\n'*}"
  printf '%s\n' "$out"
  [ -z "$mal" ] || die "landing-report — $mal malformed landing line(s) skipped in the run of $1"
  return 0
}
_lr_made() {  # <plan, or empty> <project root> [instant] -> the line, the rows, and `#malformed <n>` when any was skipped
  local root="$2" log="" src="$1" dead reqs="" row f="" l s rc rl=""
  [ -z "$1" ] || log="$(reader_log "$1" 2>/dev/null)" || log=""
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
  bionic_need log.sh log_file && bionic_need root.sh bionic_new && bionic_need time.sh iso_epoch || return 2
  if [ -n "${3:-}" ] && [ -n "$log" ] && log_file "$log"; then
    bionic_new "${TMPDIR:-/tmp}/bionic-lr" && f="$BIONIC_NEW" && awk -F'|' -v t="$3" "$_LINE_FIELDS_AWK"'(a = line_kv("at")) == "" || a <= t' "$_LOG_FILE" > "$f" \
      && src=- || { rm -f "$f"; return 2; }
  fi
  # The runs are read from the lines the report already reads: the cut at an instant, the hold's copy, else the log.
  if [ -n "$f" ]; then rl="$f"; elif [ -n "$1" ] && declare -F _proof_lines_at >/dev/null 2>&1 && _proof_lines_at "$1"; then rl="$_READER_FILE"
  elif [ -n "$log" ] && log_file "$log"; then rl="$_LOG_FILE"; fi
  # The figures from the state and the landings from the lists, in one read, led by `#none` when nothing was measured;
  # with no log, the same program over nothing.
  l="$_TIME_ISO_AWK$_READER_VERDICT_AWK"'
    function num(s) { return s ~ /^[0-9]+$/ }
    function pct(a, n, p,   i, j, x, pos, lo, fr) {
      if (n == 0) return 0
      for (i = 2; i <= n; i++) { x = a[i]; for (j = i - 1; j >= 1 && a[j] > x; j--) a[j + 1] = a[j]; a[j + 1] = x }
      pos = p * (n - 1); lo = int(pos); fr = pos - lo
      return (lo + 1 < n) ? a[lo + 1] + (a[lo + 2] - a[lo + 1]) * fr : a[lo + 1]
    }
    function pm(j,   t, i) { for (i = 1; i <= nw; i++) t[i] = PM[j, i] / 60; return sprintf("median=%.1fm p75=%.1fm", pct(t, nw, 0.5), pct(t, nw, 0.75)) }
    $1 == "count" { C[k = line_kv("of")] = line_kv("n"); if (k ~ /^(run|landed|malformed)$/) m = 1 }
    $1 == "run" { t0 = line_kv("t0") }
    $1 ~ /^(row|verdict)$/ { m = 1 }
    $1 == "row" && split(line_kv("l_parts"), p, ":") == 4 { mins[++nw] = line_kv("l_min") / 60; wts[nw] = p[1] + p[2]; for (j = 1; j <= 4; j++) PM[j, nw] = p[j] }
    $1 == "landing" { K[line_kv("kind")]++; LS[++nl] = line_kv("gate-spans"); LR[nl] = line_kv("row"); r = substr($0, 13); sub(/[|]gate-spans=[^|]*/, "", r)
      sub(/[|]kind=/, " ", r); gsub(/[|]/, " ", r); sub(/ width=$/, " width=-", r); RO[++no] = r; LI[nl] = no }
    /^  / { RO[++no] = $0 }
    END {
      # Each run of a row made ready since it last landed, as the fold counts one.
      while (rl != "" && (getline < rl) > 0) if ((e = line_ev()) != "") { w = line_kv("row")
        if (e == "ready") RY[w] = 1; else if (e == "published") delete RY[w]; else if (e == "batch") BR[line_kv("id")] = line_kv("rows")
        else if (e == "dispatch") NM[line_kv("name")] = w
        else if (e == "run" && (g = line_kv("agent")) in NM && num(a = line_kv("asked")) && num(x = line_kv("ended"))) {
          TW[w = NM[g]] = 1; if (num(d = line_kv("admitted"))) { WR[w] += d - a; WU[w] += x - d } else WR[w] += x - a }
        else if (e == "verdict" && (w in RY) && run_judged(line_kv("kind"), line_kv("result"), s = line_kv("suite")) \
          && (a = run_admitted(line_kv("reused"), line_kv("admitted"))) && (b = iso2epoch(line_kv("at"))) >= 0) {
          for (j = ++nro; j > 1 && RB[HX[j - 1]] > b; j--) HX[j] = HX[j - 1]; HX[j] = nro
          RA[nro] = a; RB[nro] = b; RN[nro] = w "/" s; v = line_kv("batch"); RW[nro] = (v != "" && BR[v] != "" && BR[v] != w) ? BR[v] : w } }
      if (rl != "") close(rl)
      for (i = 1; i <= nl; i++) { split("", HM); nh = 0; hb = ""; ng = split(LS[i] == "-" ? "" : LS[i], G, ",")
        for (g = 1; g <= ng; g++) { split(G[g], y, "-"); for (j = 1; j <= nro; j++) if (!index("," RW[h = HX[j]] ",", "," LR[i] ",")) {
          a = RA[h] > y[1] + 0 ? RA[h] : y[1] + 0; b = RB[h] < y[2] + 0 ? RB[h] : y[2] + 0
          if (b > a) { if (!(RN[h] in HM)) HO[++nh] = RN[h]; HM[RN[h]] += b - a } } }
        for (j = 1; j <= nh; j++) hb = hb (j > 1 ? "," : "") sprintf("%s:%.1fm", HO[j], HM[HO[j]] / 60)
        RO[LI[i]] = RO[LI[i]] " held-by=" (hb == "" ? "-" : hb) " test-wait " (LR[i] in TW ? "room=" (WR[LR[i]] + 0) "s run=" (WU[LR[i]] + 0) "s" : "room=- run=-") }
      for (i = 1; i <= no; i++) R = R RO[i] "\n"
      c = split(ENVIRON["LR_Q"], RU, "\n")
      for (i = 1; i <= c; i++) if (split(RU[i], q, "\t") == 4 && t0 != "" && num(q[1]) && q[1] >= t0 && (q[3] == root || index(q[3], root "/") == 1) && num(q[2]) && q[4] == 1) killed++
      if (!m) print "#none"
      printf "landings: queue=%d hand=%d git=%d · ready-to-landed median=%.1fm p75=%.1fm max=%.1fm · runs: green=%d red=%d none=%d discarded=%d red-then-green=%d run=%d absent=%d reused=%d · waited median=%ds · killed=%d\n",
        K["queue"], K["hand"], K["git"], pct(mins, nw, 0.5), pct(mins, nw, 0.75), pct(mins, nw, 1), C["green"], C["red"], C["none"], C["discarded"], C["rtg"], C["run"], C["absent"], C["reused"],
        int(pct(wts, nw, 0.5) + 0.5), killed
      printf "parts: queued %s · gate %s · suites %s · rework %s\n%s", pm(1), pm(2), pm(3), pm(4), R
      if (C["malformed"]) printf "#malformed %d\n", C["malformed"]
    }'
  s="$(LR_Q="$reqs" reader_kept_read "$src" both -v root="$root" -v rl="$rl" "$l" < "${f:-/dev/null}")"; rc=$?
  [ -n "$s" ] || s="$(LR_Q="$reqs" awk -F'|' -v root="$root" "$_LINE_FIELDS_AWK$l" < /dev/null)"
  [ -z "$f" ] || rm -f "$f"; [ "$rc" = 0 ] || return 2
  case "$s" in "#none"$'\n'*) s="${s#*$'\n'}"; ! landing_unmeasured "$1" || { echo "landings: unmeasured — the landing record holds no line/v1 events"; return 0; } ;; esac
  printf '%s\n' "$s"
}

# landing-report --hand-holds prints, under the landings line, the uses of the verbs that step round the machine, each
# kind the fold's count of the one line its verb wrote, in hand_holds_report's one line. Prose is never read.
#
#   acts           every hand act and hand landing, late turn ends aside; not in total=.
#   by-hand        each hand landing (`landed.hand`) and `what=bypass` act.
#   stop-runs      `what=stop-run` and `what=end`: a run stopped or a request ended.
#   declines       a `stop` event's `state=decline` and `state=lift`: no verb writes either, so both read 0.
#   lifts
#   holds          `what=hold` and `what=extend`, one per act. A widening of a row's files is a grant, not a hand act: an
#   extensions     old log's `what=amend` lines count in acts= and in no other field.
#   waivers        each waiver event `waive` writes, of a question or a criterion.
#   second-regressions  each regression proof past the first that cites a log the follower did not write.
#   adoptions      `what=adopt`, one per agent `adopt` took over.
#   fixed          a `finding` moved to fixed after the first publication of its row; `by=landing` is never a hand. A
#                  move whose row had no publication then is unplaced: in fixed= only with neither end set.
#   needs-you      `what=refusal|needs=person`: a refusal the person had to answer.
#
# THE WINDOW. With `--since` a kind counts what follows the run's step-3 approval (`after=`), without it every line;
# the end is the delivery or now, and nothing hand-held follows the delivery. `--own` takes both ends as written: the
# fold reads a copy of the log cut at the end, its step-3 approval at the start. With either end set the line ends
# ` · unplaced=<n>`. A call recorded after `--until` is not listed. Read-only; an absent source counts zero.
hand_holds_report() {  # <landing record> <project root> <plan> [--since <ISO>] [--until <ISO>] [--calls] [--own] -> the one hand-holds line, then with --calls each call since --since; rc 0, 2 unread
  local plan="$3" log hands="" hand=0 stp=0 ney=0 fl=0 wv=0 fix=0 hld=0 ext=0 ado=0 acts=0
  local since="" until="" want="" own="" cp="" f="" src="$plan" part=state rc u1=0
  shift 3
  while [ $# -ge 1 ]; do
    case "$1" in --since) since="${2:-}"; shift ;; --until) until="${2:-}"; shift ;; --calls) want=1 ;; --own) own=1 ;; esac
    shift
  done
  if [ -f "$plan" ] && [ ! -L "$plan" ] && _lr_reader; then
    log="$(reader_log "$plan" 2>/dev/null)" && bionic_need time.sh epoch_iso && bionic_need log.sh log_file && bionic_need root.sh bionic_new || return 2
    # The calls are the state's unshown rulings and the lists' shown ones, in the order they were recorded.
    if [ -n "$want" ] && [ -n "$since" ]; then
      bionic_need roster.sh calls_since || return 2
      part=both cp="$_ROSTER_CALL_AWK"'BEGIN { HH_CA = iso2epoch(HH_C); HH_UA = (HH_U == "" ? -1 : iso2epoch(HH_U)) } $1 == "ruling" { $0 = "one|of=" $0 }
        HH_CA >= 0 && (HH_UA < 0 || line_kv("recorded") + 0 <= HH_UA) && (c = ruling_call(HH_CA)) != "" { for (i = ++nc; i > 1 && CR[i - 1] > line_kv("recorded") + 0; i--) { CR[i] = CR[i - 1]; CC[i] = CC[i - 1] }
          CR[i] = line_kv("recorded") + 0; CC[i] = c "\n" }'
    fi
    # A window of its own is counted over a copy of the log cut at its end, its step-3 approval at its start.
    if [ -n "$own" ] && log_file "$log"; then
      bionic_new "${TMPDIR:-/tmp}/bionic-hh" && f="$BIONIC_NEW" && awk -F'|' -v s="$since" -v u="$until" -v f="$f" "$_LINE_FIELDS_AWK"'
        function z(t, e) { return length(t) == 17 ? substr(t, 1, 16) e "Z" : t }
        BEGIN { s = z(s, ":00"); u = z(u, ":59"); if (s != "") print "run/v1|ev=approval|key=step3|at=" s > f }
        line_kv("ev") == "approval" && line_kv("key") == "step3" { next }
        u == "" || (t = z(line_kv("at"), ":00")) == "" || t <= u { print > f }' "$_LOG_FILE" && src=- || { rm -f "$f"; return 2; }
    fi
    hands="$(reader_kept_read "$src" "$part" -v HH_C="$since" -v HH_U="$until" -v w="${since:+after}" "$_TIME_ISO_AWK$cp"'
      $1 == "count" { k = line_kv("of"); C[k] = line_kv(w == "" ? "n" : w); if (k ~ /^hand[.]/) a += C[k] }
      END { printf "%d %d %d %d %d %d %d %d %d %d %d\n", C["landed.hand"] + C["hand.bypass"], C["hand.stop-run"] + C["hand.end"], C["needs"], C["second"],
        C["waiver"], C["fixed"], C["hand.hold"], C["hand.extend"], C["hand.adopt"], a + C["landed.hand"], C["fixed.unplaced"]; for (i = 1; i <= nc; i++) printf "%s", CC[i] }' < "${f:-/dev/null}")"
    rc=$?; [ -z "$f" ] || rm -f "$f"; [ "$rc" = 0 ] || return 2
    read -r hand stp ney fl wv fix hld ext ado acts u1 <<< "$hands"
    [ -n "$since$until" ] || fix=$(( fix + u1 ))
  fi
  printf 'hand-holds: total=%d · acts=%d · by-hand=%d · stop-runs=%d · declines=0 · lifts=0 · holds=%d · extensions=%d · waivers=%d · second-regressions=%d · adoptions=%d · fixed=%d · needs-you=%d' \
    $(( hand + stp + hld + ext + wv + fl + ado + fix + ney )) "${acts:-0}" "${hand:-0}" "${stp:-0}" "${hld:-0}" "${ext:-0}" "${wv:-0}" "${fl:-0}" "${ado:-0}" "${fix:-0}" "${ney:-0}"
  if [ -n "$since$until" ]; then printf ' · unplaced=%d' "${u1:-0}"; fi
  printf '\n'
  case "$hands" in *$'\n'*) printf '%s\n' "${hands#*$'\n'}" ;; esac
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
  local rec="$1" root="$2" plan="$3" since="$4" until="$5" e s u st sw uw own="" no="hand-holds: not read — the run's facts could not be read"
  if [ -n "$since" ] || [ -n "$until" ]; then
    hand_holds_report "$rec" "$root" "$plan" ${since:+--since "$since"} ${until:+--until "$until"} --own || { printf '%s\n' "$no"; return 2; }
    printf 'hand-holds window: since %s · until %s\n' "${since:-the first line}" "${until:-now}"
    return 0
  fi
  e="$(hand_holds_window "$plan")" || { printf '%s\n' "$no"; return 2; }
  IFS=$'\t' read -r s u st <<< "$e"
  [ "$s" != - ] || s=""
  [ "$u" != - ] || u=""
  # a delivered run's window ends at its delivery, read as a window of its own
  [ "$st" != delivered ] || own=--own
  if [ -n "$s" ] || [ -n "$u" ]; then hand_holds_report "$rec" "$root" "$plan" ${s:+--since "$s"} ${u:+--until "$u"} $own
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
  line_published_event "$PV_PLAN" "row=$PV_ID" "commit=$RL_COMMIT" kind=record "by=$ROW_WRITER" "why=$RL_ARTIFACT" >/dev/null \
    || poker_unwritten "the landing of $PV_ID in the run's log" tick 1
  line_landing_writes "$PV_PLAN" "$PV_ID" "$RL_COMMIT" "$RL_AT" \
    || say "UNSETTLED $PV_ID — landed at $RL_COMMIT; the findings it settles are not moved or their asks not closed"
  say "landed $PV_ID — its record $RL_ARTIFACT at the working head $RL_COMMIT"
  exit 0
}

# reviews-part <row> renders the release entry's `### The reviews` (`line_reviews_state`) and commits it where
# `part_target` says, so the branch the pull request is opened from carries it; `release` does the same on the working
# branch (`reviews_part_land`). In the release order it refuses until `approved: release` is written, since its last
# lines are the release reply's waivers. The judge reads the commit at its parent, by the event (`proof_part_base`).
# The run's log gains `ev=published|part=reviews|commit=<c>|branch=<b>|tree=<t>|by=<row>`. Nothing to render, or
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
  local plan="$1" root="$2" rec="${3:-}" top br wb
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
  part_target_working "$plan" "$root"
}
part_target_working() {
  local plan="$1" root="$2" wb co
  wb="$(plan_working_branch "$plan")"; PT_BRANCH="$wb"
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
  line_published_event "$PV_PLAN" "part=$2" "commit=$LINE_RV_COMMIT" "branch=$PT_BRANCH" "tree=$PT_TREE" "by=$PV_ID" \
    || poker_unwritten "the run's log ($PT_BRANCH moved to ${LINE_RV_COMMIT:0:12}; append ev=published|part=$2|commit=$LINE_RV_COMMIT|branch=$PT_BRANCH|tree=$PT_TREE|by=$PV_ID to $(line_log "$PV_PLAN" 2>/dev/null || printf 'the log') by hand)" "" 1
}
# reviews_part_land <command to run again> -> LINE_RV_STATE at PT_HEAD; at `renders` the part is committed (`part_land`)
reviews_part_land() {
  local tmp
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/reviews-part.XXXXXX")" || poker_unwritten "a temporary directory in ${TMPDIR:-/tmp}" "$1"
  if ! line_reviews_state "$PV_PLAN" "$PT_TREE" "$PT_HEAD" "$PT_BRANCH" "$tmp/new"; then
    rm -rf "$tmp"; die "REFUSED — the part cannot be rendered: $LINE_RV_SAID. Nothing was rendered."; exit 2
  fi
  [ "$LINE_RV_STATE" = renders ] || { rm -rf "$tmp"; return 0; }
  part_land integrate reviews "line: the $LINE_RV_VER entry's reviews, rendered from the plan before the pull request" \
    "reviews-part: $PV_ID" "$tmp"
}
poker_verb_reviews_part() {
  local row kind status ah call="bash $HOOK_DIR/session-poker.sh"
  if ! plan_verb_id_ok "$PV_ID"; then
    die "REFUSED — '$(clean "$PV_ID")' is not one row id; nothing was rendered." no
    exit 1  # no lift: no row can hold it
  fi
  plan_verb_open reviews-part
  poker_need line.sh line_reviews_state "reviews-part $PV_ID"; poker_need proof.sh proof_branch_head "reviews-part $PV_ID"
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
  part_target "$PV_PLAN" "$PV_REPO"
  if [ -z "$PT_HEAD" ]; then
    die "REFUSED — $PT_SAID; nothing was rendered."
    exit 2
  fi
  reviews_part_land "reviews-part $PV_ID"
  case "$LINE_RV_STATE" in
    none) say "reviews-part — nothing to render: $LINE_RV_SAID."; exit 0 ;;
    listed)
      say "reviews-part — the $LINE_RV_VER entry's ### The reviews on $PT_BRANCH already lists the plan's $LINE_RV_N review and waiver lines; nothing was made."
      exit 0 ;;
  esac
  say "reviews-part — $LINE_RV_N review and waiver lines rendered under ### The reviews of the $LINE_RV_VER entry, committed ${LINE_RV_COMMIT:0:12} on $PT_BRANCH in $PT_TREE; open the pull request from the working branch once it carries it."
  exit 0
}

# release <version> approves the release at the working head, pushes the working branch to `origin` and opens its pull
# request against the integration branch with gh: one act, on one word of the person's. It records the approval
# (`approval key=release head= version=`) unless one holds for the head, then `part=pr url= branch= commit= base= by=publish`
# (`reader <plan> pr`). Every refusal comes before anything is written: a version the plan does not name, an unproven
# version, a failing review or an unread change exit 1; a refused summary exits 2. The entry's reviews are written next,
# then the approval. A request the log holds at this
# head, branch and base exits 0; at a new head the branch is pushed and the request kept.
# A failed outward act exits 4, records no request, and opens the ask
# `pr:<working branch>` with the cause; a later success closes it. Nothing forces a push or sets an upstream.
# Its host calls are host_gh and publish_push, as the `host-account:` account: one token, asked once, in no argv.
# --by-hand <address> records a request opened by hand, after every refusal, and calls nothing; a plan with no version takes it alone.
PUBLISH_EXIT_OUTWARD=4
publish_failed() {  # <working branch> <head> <what failed> <cause> -> the ask opened, the failure said, exit 4
  local key cause said
  key="$(line_ask_key pr "$1")"
  cause="$(printf '%s' "$4" | tr '\n\r\t|' '    ' | sed 's/  */ /g; s/^ //; s/ $//')"
  proof_owed open --answers - "$key" "release: the pull request" "release of $1 at ${2:0:12} failed: $3: ${cause:-no cause given}"
  said="$(OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_said "$key")" || said=""
  die "FAILED — $3: ${cause:-no cause given}. No pull request was recorded.${said:+ $said} Run again once it is mended: bash $HOOK_DIR/session-poker.sh release $RL_SAID, or, opened by hand: release $RL_SAID --by-hand <address>"
  exit "$PUBLISH_EXIT_OUTWARD"
}
publish_push() {
  (
    if [ -n "$HOST_TOKEN" ]; then
      n="${GIT_CONFIG_COUNT:-0}"
      export BIONIC_PUSH_TOKEN="$HOST_TOKEN" "GIT_CONFIG_KEY_$n=credential.https://github.com.helper" "GIT_CONFIG_VALUE_$n=" \
        "GIT_CONFIG_KEY_$((n + 1))=credential.https://github.com.helper" GIT_CONFIG_COUNT="$((n + 2))" \
        "GIT_CONFIG_VALUE_$((n + 1))=!f() { if [ \"\$1\" = get ]; then printf 'username=x-access-token\\npassword=%s\\n' \"\$BIONIC_PUSH_TOKEN\"; fi; }; f"
    fi
    GIT_TERMINAL_PROMPT=0 git -C "$PV_REPO" push --quiet origin "$1:refs/heads/$2" 2>&1 >/dev/null
  )
}
publish_account() {
  host_account "$PV_REPO" push
  case $? in
    0) ;;
    3) die "REFUSED — the project names host-account: $HOST_ACCOUNT, and origin's push address $HOST_WHY is not https://github.com/, so a push as $HOST_ACCOUNT cannot be steered. Nothing was pushed and no pull request was opened. Point origin at its https address, or take host-account: out of .bionic/config.yaml, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
       exit 2 ;;
    *) die "REFUSED — the project names host-account: $HOST_ACCOUNT, and gh gave no token for it: $HOST_WHY. Nothing was pushed and no pull request was opened. Sign it in with gh auth login, or mend host-account: in .bionic/config.yaml, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
       exit 2 ;;
  esac
}
release_approve() {  # <head> <version>
  approval_who
  proof_approval_event "$PV_PLAN" release "by=$AP_WHO" "head=$1" "said=release ${2:-${1:0:12}}" "version=$2" \
    || poker_unwritten "the release approval in the run's log of $PV_PLAN; nothing was pushed" release
  proof_owed close approve:release release
}
release_record() {  # <url> <working branch> <head> <base> <publish|hand>
  line_published_event "$PV_PLAN" part=pr "url=$1" "branch=$2" "commit=$3" "base=$4" "by=$5" \
    || poker_unwritten "the run's log (the pull request of $2 at ${3:0:12} is $1; append ev=published|part=pr|url=$1|branch=$2|commit=$3|base=$4|by=$5 to $(line_log "$PV_PLAN" 2>/dev/null || printf 'the log') by hand)" release 1
  proof_owed close "$(line_ask_key pr "$2")" release
}
release_merge_say() { say "To merge it${RL_URL:+, if it is open}, which asks the person: gh pr merge $1 --merge --match-head-commit $2"; }
poker_verb_release() {
  local wb base head ah pr pr_url="" pr_commit="" pr_branch="" pr_base="" rc out err url body="" title="" draft ver q rq why d
  plan_verb_open release
  if bionic_need plan-read.sh plan_shape_faults && out="$(plan_shape_faults "$PV_PLAN")"; then
    die "REFUSED — the plan breaks the rules its write is held to, so nothing was pushed:"$'\n'"${out//$'\t'/: }"$'\n'"Repair each part named, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 2
  fi
  { _line_load_proof && declare -F proof_approved_head >/dev/null 2>&1 && _proof_reader_load \
    && declare -F reader_q_pr >/dev/null 2>&1 && bionic_need host.sh host_account; } \
    || poker_unloaded "lib/proof.sh, lib/reader.sh or lib/host.sh" release
  ver="$(plan_frontmatter_get "$PV_PLAN" release)"
  if [ "$ver" != "$RL_VER" ] || [ -z "$ver$RL_URL" ]; then
    out="${ver:-<the version, once the plan names it>, or, opened by hand: release --by-hand <address>}"
    [ -z "$RL_URL" ] || out="${ver:+$ver }--by-hand $RL_URL"
    # No lift: past it the plan's own version would be approved and pushed, not the one typed.
    die "REFUSED — release $RL_SAID is not the plan's version: its release: is ${ver:-none}, and the person's word is for the version it names. Nothing was written, pushed or opened. Fix: bash $HOOK_DIR/session-poker.sh release $out" no
    exit 1
  fi
  wb="$(plan_working_branch "$PV_PLAN")"; base="$(plan_integration_branch "$PV_PLAN")"
  if [ -z "$wb" ]; then
    die "REFUSED — the plan's header names no working-branch:, and release opens the working branch's request against the integration branch. Nothing was pushed. Add it to the header, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 2
  fi
  if [ -z "$base" ]; then
    die "REFUSED — the plan's header names no integration-branch:, and release opens the working branch's request against the integration branch. Nothing was pushed. Add it to the header, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 2
  fi
  head="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || head=""
  if [ -z "$head" ]; then
    die "REFUSED — the working branch $wb names no commit in $PV_REPO; nothing was pushed. Commit the work on it, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 2
  fi
  draft="$(pr_draft "$PV_REPO")"; rc=$?
  if [ "$rc" -eq 2 ]; then
    die "REFUSED — .bionic/config.yaml says pr-draft: $draft, which is neither true nor false, so whether the request opens as a draft is not known. Nothing was pushed and no pull request was opened. Set it to true or false, or take it out, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 2
  fi
  draft=""; [ "$rc" -ne 0 ] || draft=--draft
  # The person's word for this version is the approval; one of this version kept for the head is not written again.
  ah="$(proof_approved_head "$PV_PLAN" release 2>/dev/null)"; rc=$?
  [ "$rc" -ne 2 ] || poker_fold_unread release
  [ -n "$ah" ] && cur8_release_holds "$ah" "$head" && [ "$(line_release_version "$PV_PLAN")" = "$ver" ] || ah=""
  if out="$(proof_unproven "$PV_PLAN" "$PV_REPO" "$head")"; then
    die "REFUSED — a release is approved and leaves the machine only on a proven version: $out. Nothing was written, pushed or opened. Run again once it is proven: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 1
  fi
  # A review question held at the head holds the request; only a passing reading or the person's waiver answers it.
  rq="$(release_grounds "$PV_PLAN" "$head" "$PV_REPO" 2>/dev/null)"; [ "$?" -ne 2 ] || poker_fold_unread release
  out="$(printf '%s\n' "$rq" | awk -F'\t' 'sub(/^review:/, "", $2) { s = s ($2 == q ? "; " : (q == "" ? "" : "), ") $2 " (") $3; q = $2 } END { if (q != "") print s ")" }')"
  if [ -n "$out" ]; then
    why=""
    for q in $(printf '%s\n' "$rq" | awk -F'\t' 'sub(/^review:/, "", $2) && !s[$2]++ { print $2 }'); do
      owed_review_act "$q" "$PV_PLAN" "$PV_REPO" >/dev/null; rc=$?
      if [ "$rc" = 3 ]; then why="${why}Dispatch the $q review, which registers its record: bash $HOOK_DIR/session-poker.sh brief <its review row>. "
      else
        case $'\n'"$rq" in *$'\n'"red	review:$q	"*) d="release over it by a decision: bash $HOOK_DIR/session-poker.sh $OWED_OVER" ;;
          *) d="waive it, on the person's word: bash $HOOK_DIR/session-poker.sh waive $q --why '<why>'" ;; esac
        why="$why$(owed_review_said "$q" "$PV_PLAN" "$PV_REPO" || printf 'No work of yours passes %s: %s.' "$q" "$d") "
      fi
    done
    die "REFUSED — the review question $out is not passed at ${head:0:12}, so the release is not approved. Nothing was written, pushed or opened. ${why}Then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
    exit 1
  fi
  pr="$(_proof_ask "$PV_PLAN" reader_q_pr "$PV_PLAN")"; rc=$?
  [ "$rc" -le 1 ] || poker_fold_unread release
  if [ "$rc" -eq 0 ]; then
    pr_url="$(printf '%s\n' "$pr" | sed -n 's/^url=//p')"; pr_commit="$(printf '%s\n' "$pr" | sed -n 's/^commit=//p')"
    pr_branch="$(printf '%s\n' "$pr" | sed -n 's/^branch=//p')"; pr_base="$(printf '%s\n' "$pr" | sed -n 's/^base=//p')"
    [ "$pr_branch" = "$wb" ] && [ "$pr_base" = "$base" ] && [ -n "$pr_url" ] || pr_url=""
  fi
  if [ -n "$RL_URL" ] || { [ -n "$pr_url" ] && [ "$pr_commit" = "$head" ]; }; then
    out=""; [ -n "$ah" ] || { release_approve "$head" "$ver"; out=", and ${ver:-the release} is approved at ${head:0:12}"; }
    [ "${RL_URL:-$pr_url} $head" = "$pr_url $pr_commit" ] || { pr_url="$RL_URL"; release_record "$pr_url" "$wb" "$head" "$base" hand; }
    say "release — the pull request $pr_url is recorded as carrying $wb at ${head:0:12} against $base; nothing was pushed or opened$out."
    # What the host holds is not known here, so a commit could land past a merge: the command that writes the part is said.
    if [ -n "$RL_URL" ]; then
      if ! line_reviews_state "$PV_PLAN" "$PV_REPO" "$head" "$wb"; then say "release — $(bionic_unread "the reviews the $ver entry lists"): $LINE_RV_SAID"
      elif [ "$LINE_RV_STATE" = renders ]; then
        out=""; ! bionic_need fill.sh fill_integrate_ids || out="$(fill_integrate_ids "$PV_PLAN")"
        say "release — the $ver entry does not list the run's $LINE_RV_N review and waiver lines. If the request is not merged, write them first: bash $HOOK_DIR/session-poker.sh reviews-part ${out:-<the integrate row>}, push $wb, then say this release again."
      fi
    fi
    release_merge_say "$pr_url" "$head"
    exit 0
  fi
  git -C "$PV_REPO" remote get-url origin >/dev/null 2>&1 \
    || publish_failed "$wb" "$head" "no remote named origin in $PV_REPO" "add the project's remote as origin"
  publish_account
  # A merged request takes no more commits.
  if [ -n "$pr_url" ]; then
    out="$(line_pr_state "$PV_REPO" "$pr_url")" || publish_failed "$wb" "$head" "the state of $pr_url" "$out"
    [ "${out%% *}" != MERGED ] || pr_url=""
  fi
  if [ -z "$pr_url" ]; then
    body="$(pr_body "$PV_PLAN" "$(docs_root "$PV_REPO")" "$PV_REPO")" && title="$(pr_title "$PV_PLAN")" || {
      die "REFUSED — ${title:-$body}. Nothing was pushed and no pull request was opened; mend it, then run again: bash $HOOK_DIR/session-poker.sh release $RL_SAID"
      exit 2
    }
  fi
  # After the last refusal and before the approval, so no request opens on an entry without its reviews.
  PV_ID=release; part_target_working "$PV_PLAN" "$PV_REPO"; reviews_part_land "release $RL_SAID"
  if [ "$LINE_RV_STATE" = renders ]; then head="$LINE_RV_COMMIT"; [ -n "$ah" ] && cur8_release_holds "$ah" "$head" || ah=""; fi
  [ -n "$ah" ] || release_approve "$head" "$ver"
  err="$(publish_push "$head" "$wb")" \
    || publish_failed "$wb" "$head" "the push of $wb to origin" "$err"
  if [ -z "$pr_url" ]; then
    pr_url="$(cd "$PV_REPO" && host_gh pr list --head "$wb" --base "$base" --state open --json url --jq '.[0].url // empty' < /dev/null 2>/dev/null)" || pr_url=""
    case "$pr_url" in http://*|https://*) ;; *) pr_url="" ;; esac
  fi
  url="$pr_url"
  if [ -z "$url" ]; then
    command -v gh >/dev/null 2>&1 || publish_failed "$wb" "$head" "the pull request against $base" "gh, the host's command line tool, is not on the PATH"
    err="$(mktemp "${TMPDIR:-/tmp}/publish.XXXXXX")" || publish_failed "$wb" "$head" "the pull request against $base" "no temporary file for gh's errors"
    out="$(cd "$PV_REPO" && host_gh pr create --base "$base" --head "$wb" --title "$title" --body "$body" ${draft:+--draft} < /dev/null 2> "$err")"; rc=$?
    if [ "$rc" -ne 0 ]; then
      out="$(cat "$err")"; rm -f "$err"
      publish_failed "$wb" "$head" "the pull request against $base (gh exited $rc)" "$out"
    fi
    rm -f "$err"
    url="$(printf '%s\n' "$out" | /usr/bin/grep -E '^https?://' | tail -1)"
    [ -n "$url" ] || publish_failed "$wb" "$head" "the pull request against $base" "gh answered no address: $out"
  fi
  release_record "$url" "$wb" "$head" "$base" publish
  if [ -n "$pr_url" ]; then
    say "release — $ver approved at ${head:0:12}; $wb pushed to origin; the pull request $url carries it against $base."
  elif [ -n "$draft" ]; then
    say "release — $ver approved at ${head:0:12}; $wb pushed to origin; pull request $url opened as a draft against $base. The host merges a draft only once the person marks it ready: gh pr ready $url"
  else
    say "release — $ver approved at ${head:0:12}; $wb pushed to origin; pull request $url opened against $base."
  fi
  release_merge_say "$url" "$head"
  exit 0
}

# correction: lines of this release's entry in CHANGELOG.md past the release approval keep it, on the person's
# word; one event names both heads and the file's blob. Code, a test, configuration or a line outside the entry is
# refused by name, exit 1.
poker_verb_correction() {
  local ah head ver f out plist blob who
  plan_verb_open correction
  { _line_load_proof && _proof_reader_load && bionic_need prose.sh prose_path; } \
    || poker_unloaded "lib/proof.sh, lib/reader.sh or lib/prose.sh" correction
  head="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || head=""
  ah="$(proof_approved_head "$PV_PLAN" release 2>/dev/null)" || ah=""
  ver="$(plan_frontmatter_get "$PV_PLAN" release)"
  if [ -z "$ah" ] || [ -z "$ver" ] || [ "$ah" = "$head" ] || ! git -C "$PV_REPO" merge-base --is-ancestor "$ah" "$head" 2>/dev/null; then
    # No lift: with no approved head there is nothing a correction stands on, and its event would name none.
    die "REFUSED — a correction is a change past the head the user approved for release, and the working head ${head:0:12} is past no approved head (${ah:0:12}) of a plan naming its release: (${ver:-none}). Nothing was written. Fix: the release first: bash $HOOK_DIR/session-poker.sh release ${ver:-<version>}" no
    exit 1
  fi
  plist="$(prose_list "$PV_REPO" 2>/dev/null)"
  while IFS= read -r f; do
    [ -z "$f" ] || [ "$f" = CHANGELOG.md ] || { ! _proof_release_path "$f" && prose_path "$f" "$plist"; } && continue
    die "REFUSED — $f changed past the approved head ${ah:0:12}: code, a test or configuration is no correction, and needs the release at the new head (bash $HOOK_DIR/session-poker.sh release $ver). Nothing was written."
    exit 1
  done <<CORRECTION_PATHS
$(git -C "$PV_REPO" log --format= --name-only --no-renames "$ah..$head" 2>/dev/null)
CORRECTION_PATHS
  git -C "$PV_REPO" diff --quiet "$ah" "$head" -- CHANGELOG.md 2>/dev/null; case $? in
    # No lift: there is no line changed, so the event would record a correction of nothing.
    0) die "REFUSED — CHANGELOG.md is unchanged past the approved head ${ah:0:12}: there is nothing to correct, and prose past the approval keeps it already. Nothing was written. Fix: release it as it stands: bash $HOOK_DIR/session-poker.sh release $ver" no; exit 1 ;;
    1) out="$(correction_outside "$ah" "$head" "$ver")" ;;
    *) false ;;
  esac || { die "REFUSED — git cannot read the change past ${ah:0:12}; nothing was written. Run again: bash $HOOK_DIR/session-poker.sh correction"; exit 2; }
  if [ -n "$out" ]; then
    die "REFUSED — CHANGELOG.md changes $out, outside the ## $ver entry: a line of another entry is no correction, and needs the release at the new head (bash $HOOK_DIR/session-poker.sh release $ver). Nothing was written."
    exit 1
  fi
  approval_who; who="$AP_WHO"
  blob="$(git -C "$PV_REPO" rev-parse -q --verify "$head:CHANGELOG.md")"
  line_event "$PV_PLAN" correction "from=$ah" "head=$head" "changelog=$blob" "by=$who" \
    || poker_unwritten "the correction in the run's log of $PV_PLAN" correction
  say "correction — ${head:0:12} changes lines of the ## $ver entry past the approved head ${ah:0:12}, on the word of $who; the release carries it with no new approval: bash $HOOK_DIR/session-poker.sh release $ver"
  exit 0
}
# correction_outside <from> <to> <release> -> nothing when each line CHANGELOG.md changes lies in the `## <release>`
# entry on its own side, else the first that does not; rc 1 when git cannot diff.
correction_outside() {
  local d a b
  d="$(git -C "$PV_REPO" diff -U0 --no-renames "$1" "$2" -- CHANGELOG.md 2>/dev/null)" || return 1
  a="$(git -C "$PV_REPO" show "$1:CHANGELOG.md" 2>/dev/null | correction_span "$3")"
  b="$(git -C "$PV_REPO" show "$2:CHANGELOG.md" 2>/dev/null | correction_span "$3")"
  printf '%s\n' "$d" | awk -v a="${a:-0 0}" -v b="${b:-0 0}" '
    function off(s, n, w,   r) { split(w, r, " "); return n > 0 && (s < r[1] + 0 || s + n - 1 > r[2] + 0) }
    /^@@ / { split(substr($2, 2), o, ","); split(substr($3, 2), w, ",")
      if (!(2 in o)) o[2] = 1; if (!(2 in w)) w[2] = 1
      if (off(o[1] + 0, o[2] + 0, a)) { print "line " o[1] " of the approved head"; exit }
      if (off(w[1] + 0, w[2] + 0, b)) { print "line " w[1]; exit } }'
}
correction_span() {  # <release> < changelog -> `<first> <last>` line of its `## <release>` entry; nothing when none
  awk -v h="## $1 " 'e && /^## / { print s, NR - 1; e = 0; exit } !s && index($0 " ", h) == 1 { s = NR; e = 1 } END { if (e) print s, NR }'
}

# The request's body is seven sections in order. Summary, What changed and Upgrade notes are the orchestrator's, in
# `pr-summary.md` beside the run's log; Testing, Review, Known limits and Decision records are printed by `pr-facts`:
#   Testing           the whole run of the version (lib/follow.sh `follow_result`), else the one standing for it
#                     (`proof_stands`), its files as its log counts them, or none; the tasks landed and by
#                     cause with the own ones (`units_growth_said`); the run's counts (`run_counts`)
#   Review            each question's newest review proof or waiver, then each bad result the person released over
#   Known limits      each carried finding's stated sentence (`known_limits_part`)
#   Decision records  each ADR whose `wave:` is the run's (`decisions_all`)
# A count is written `<n> of <m>`: publish refuses a summary stating a count the facts do not, one with a written
# section missing or empty, and one with a heading of its own. The title is the summary's first line, `# <title>`,
# which the body does not carry; a summary with none, or one over 72 characters, is refused before the push.
# A project that names a template (`pr-template:`, lib/roots.sh `pr_template`) gets that template's sections in its
# order in place of the seven: the summary writes each but `## Proof`, which the tool fills from the facts, and a
# section the summary leaves unwritten is left out, as a template's optional sections are. The title is the same. A
# template with no Proof ends the body with what the release goes over, and `## Known limits` when a finding is carried.
PR_WRITTEN='Summary|What changed|Upgrade notes'
PR_KL_NONE='- None deferred.'
pr_facts() {  # <plan> <docs root> <tree> -> the four fact sections; rc 2, nothing printed, when the run's facts cannot be read
  local plan="$1" rv kl slug adr rc t c st h w log n=0 counts said over
  { _line_load_proof && _proof_reader_load && bionic_need follow.sh follow_result; } >/dev/null 2>&1 || return 2
  rv="$(reader_q_reviews "$plan")" && slug="$(proof_plan_slug "$plan")" \
    || return 2
  kl="$(known_limits_part "$plan"; rc=$?; [ "$rc" -ne 1 ] || printf -- '- %s, deferred, states no sentence.\n' "$KL_UNSTATED"; exit "$rc")"
  [ "$?" -ne 2 ] || return 2
  counts="$(run_counts "$plan" "$3")" || return 2
  said="$(units_growth "$plan" 2>/dev/null | units_growth_said)"
  # The version's own run, green or red, else the run that stands for it with only prose landed since.
  h="$(proof_branch_head "$plan" "$3")" || h=""
  over="$(release_over "$plan" "$h")" || [ "$?" = 1 ] || return 2
  w="$(follow_result "$plan" "$h")"; rc=$?
  if [ "$rc" = 1 ]; then
    st="$(proof_stands "$plan" "$3" "$h" 2>/dev/null)" || return 2
    case "$st" in covered*|red*) IFS=$'\t' read -r _ h n _ <<< "$st"; w="$(follow_result "$plan" "$h")"; rc=$? ;; esac
  fi
  case "$rc" in
    0)
      IFS=$'\t' read -r st log _ <<< "$w"
      case "$log" in /*) ;; *) log="$2/$log" ;; esac
      c="$(proof_floor_owed "$log" count)"
      case "$c" in '') c="its log holds no count of files" ;; *) c="${c%/*} of ${c#*/} test files green" ;; esac
      case "$n" in 0) n="" ;; 1) n=", 1 landing since" ;; *) n=", $n landings since" ;; esac
      if [ "$st" = red ]; then st=failed; else st=passed; fi
      t="- The whole run at \`${h:0:12}\`$n: it $st, $c." ;;
    1) t="- No whole run of this version has a result." ;;
    *) return 2 ;;
  esac
  t="$t"$'\n'"$(printf '%s\n' "$counts" | SAID="$said" awk '
    { for (i = 2; i <= NF; i++) if (split($i, kv, "=") == 2) { if (k) c = c (c == "" ? "" : ", ") kv[2] " " kv[1]; else v[kv[1]] = kv[2]; k = k || kv[1] == "calls" } }
    END { n = split(ENVIRON["SAID"], S, "\n")
          printf "- %d of %d tasks landed; %s.\n", v["landed"], v["tasks"], S[1]
          for (i = 2; i <= n; i++) if (S[i] != "") printf "- Own task %s.\n", S[i]
          printf "- %d %s.\n", v["full-runs"], (v["full-runs"] == 1 ? "full run" : "full runs")
          if (v["criteria"]) printf "- %d of %d criteria met, %d waived.\n", v["met"], v["criteria"], v["waived"]
          if (v["yours"]) printf "- The person'"'"'s own criteria: %d of %d met, %d waived.\n", v["yours-met"], v["yours"], v["yours-waived"]
          printf "- The orchestrator'"'"'s calls: %s.", (c == "" ? "none" : c) }')"
  rv="$(printf '%s\n' "$rv" | awk -F'|' "$_READER_AWK"'
    { q = line_kv("question"); if (q == "") next; if (!(q in r)) o[++n] = q
      r[q] = (ev() == "waiver") ? "waived" : line_kv("result") " by " line_kv("reader") ", " line_kv("evidence") (line_kv("lift") == "" ? "" : ", past a refusal the person lifted") }
    END { if (!n) print "- No review is recorded."; for (i = 1; i <= n; i++) print "- " o[i] ": " r[o[i]] }')${over:+$'\n'$over}"
  adr="$(decisions_all "$2" | awk -v s="$slug ADR-" 'index($0, s) == 1 { print "- " substr($0, length(s) - 3); f = 1 } END { if (!f) print "- None written." }')"
  c="$(printf '%s\n' "$kl" | /usr/bin/grep '^- ')" || c="$PR_KL_NONE"
  printf '## Testing\n\n%s\n\n## Review\n\n%s\n\n## Known limits\n\n%s\n\n## Decision records\n\n%s\n' "$t" "$rv" "$c" "$adr"
}
# pr_template_shape <template> -> `lead` when it holds text before its first heading, `head<TAB><heading>` for each
# `## ` heading in order, and `table<TAB><header><TAB><separator>` when its Proof section shows a table; rc 1 when it
# holds no heading. A guide that wraps its template in a fence has headings of its own outside it, so the headings are
# those of the first fenced block that holds one, and only when no fenced block does are they the ones outside fences.
pr_template_shape() {
  awk '
    { sub(/\r$/, "") }
    FNR == 1 { inf = 0; nb = 0; pass++ }
    /^[ \t]*(```|~~~)/ { if (inf) inf = 0; else { inf = 1; nb++ } next }
    pass == 1 { if (inf && !fb && /^## /) fb = nb; next }
    (fb ? (inf && nb == fb) : !inf) {
      if (/^## /) { h = substr($0, 4); sub(/[ \t]+$/, "", h); printf "head\t%s\n", h; hn++; cur = h; tl = 0; next }
      if (!hn) { if (/[^[:space:]]/ && !ld) { print "lead"; ld = 1 } next }
      if (cur == "Proof" && /^[ \t]*\|/ && !tb) {
        if (++tl == 1) th = $0; else if (/^[ \t|:-]+$/) { printf "table\t%s\t%s\n", th, $0; tb = 1 } }
    }
    END { exit !hn }' "$1" "$1"
}
# pr_proof [<table header> <separator>] < the facts -> the Proof section: each line pr-facts prints of the whole run,
# the tests and the reviews, as it prints it, or under a header as a row `| <section>: <subject> | <result> |`, the
# subject being the line's words before its first `: ` (with none, the section alone), so no figure is one the facts lack.
# A known limit is `- Known limits: <sentence>` or `| Known limits | <sentence> |`, its sentence whole.
pr_proof() {
  awk -v hd="${1:-}" -v sp="${2:-}" '
    /^## / { sec = substr($0, 4); on = (sec == "Testing" || sec == "Review" || sec == "Known limits"); next }
    on && /^- / {
      b = substr($0, 3)
      if (hd == "") { print (sec == "Known limits" ? "- " sec ": " b : $0); next }
      if (!rows++) { print hd; print sp }
      gsub(/\|/, "/", b)
      if (sec == "Known limits") { printf "| %s | %s |\n", sec, b; next }
      sub(/\.$/, "", b)
      k = index(b, ": ")
      if (k) printf "| %s: %s | %s |\n", sec, substr(b, 1, k - 1), substr(b, k + 2); else printf "| %s | %s |\n", sec, b }'
}
# pr_body <plan> <docs root> <tree> -> the request's body: the summary's three written sections in their order, then the
# facts; or, with a template named, the template's sections in its order and its Proof filled from the facts; rc 1,
# printing only the fault, when the summary or the template is refused or the facts cannot be read
pr_body() {
  local sum facts out c tpl shape th="" sp="" order="$PR_WRITTEN" parts="$PR_WRITTEN" fill="" lead=0 proof=""
  sum="$(pr_summary_file "$1")" && facts="$(pr_facts "$1" "$2" "$3")" \
    || { printf "the run's facts could not be read"; return 1; }
  tpl="$(pr_template "$3")"
  if [ -n "$tpl" ]; then
    [ -f "$tpl" ] && [ -r "$tpl" ] \
      || { printf 'the pull request template %s, named by pr-template: in .bionic/config.yaml, cannot be read' "$tpl"; return 1; }
    shape="$(pr_template_shape "$tpl")" \
      || { printf 'the pull request template %s holds no ## heading, inside a fence or outside one' "$tpl"; return 1; }
    order="$(printf '%s\n' "$shape" | awk -F'\t' '$1 == "head" { printf "%s%s", s, $2; s = "|" }')"
    parts="$(printf '%s\n' "$shape" | awk -F'\t' '$1 == "head" && $2 != "Proof" { printf "%s%s", s, $2; s = "|" }')"
    case "|$order|" in *"|Proof|"*) fill=Proof ;; esac
    case "$shape" in lead|lead$'\n'*) lead=1 ;; esac
    IFS=$'\t' read -r _ th sp <<PR_TABLE
$(printf '%s\n' "$shape" | awk -F'\t' '$1 == "table"')
PR_TABLE
    proof="$(printf '%s\n' "$facts" | pr_proof "$th" "$sp")"
  fi
  if [ ! -f "$sum" ]; then
    if [ -n "$tpl" ]; then
      printf 'there is no summary at %s: write the sections of the template %s but ## Proof, the facts read with pr-facts' "$sum" "$tpl"
    else
      printf 'there is no summary at %s: write its ## Summary, ## What changed and ## Upgrade notes, the facts read with pr-facts' "$sum"
    fi
    return 1
  fi
  out="$(PR_FILL="$proof" awk -v parts="$parts" -v order="$order" -v fill="$fill" -v tpl="$tpl" -v lead="$lead" '
    function trim(b) { sub(/^\n+/, "", b); sub(/\n+$/, "", b); return b }
    BEGIN { n = split(parts, p, "|"); for (i = 1; i <= n; i++) want[p[i]] = 1; m = split(order, o, "|") }
    NR == 1 && /^# / { next }
    /^## / { h = substr($0, 4); if (!(h in want)) { bad = h; exit } cur = h; next }
    cur != "" { t[cur] = t[cur] $0 "\n"; if ($0 ~ /[^[:space:]]/) full[cur] = 1 }
    cur == "" && lead { t0 = t0 $0 "\n"; if ($0 ~ /[^[:space:]]/) full0 = 1 }
    END { if (bad != "") {
            if (tpl == "") print "its heading ## " bad " is none of the three written sections"
            else if (bad == fill) print "its heading ## " bad " is the section the tool fills from the facts"
            else print "its heading ## " bad " is none of the sections of the template " tpl
            exit 1 }
          if (tpl == "") { for (i = 1; i <= n; i++) if (!full[p[i]]) { print "its section ## " p[i] " is empty or missing"; exit 1 } }
          else { for (i = 1; i <= n; i++) if (full[p[i]]) w = 1
                 if (n && !w) { print "it writes none of the sections of the template " tpl; exit 1 } }
          if (full0) printf "%s\n\n", trim(t0)
          for (i = 1; i <= m; i++) {
            if (o[i] == fill) b = ENVIRON["PR_FILL"]; else if (full[o[i]]) b = t[o[i]]; else continue
            printf "## %s\n\n%s\n\n", o[i], trim(b) } }' "$sum")" \
    || { printf 'the summary %s is refused: %s' "$sum" "$out"; return 1; }
  c="$(comm -23 <(printf '%s\n' "$out" | /usr/bin/grep -oE '[0-9]+ of [0-9]+' | sort -u) \
                <(printf '%s\n' "$facts" | /usr/bin/grep -oE '[0-9]+ of [0-9]+' | sort -u) | head -1)"
  [ -z "$c" ] || { printf "the summary %s states '%s', a count the facts pr-facts prints do not state" "$sum" "$c"; return 1; }
  # A template with no Proof takes no facts, but what the release goes over and a known limit are the person's to read
  # wherever the body is shaped.
  if [ -n "$tpl" ] && [ -z "$fill" ]; then
    c="$(printf '%s\n' "$facts" | awk -v none="$PR_KL_NONE" '/^## / { h = $0; next }
      h == "## Review" ? !/^- Released over: / : h != "## Known limits" || !/^- / || $0 == none { next }
      { printf "%s%s\n", (h == s ? "" : "\n" h "\n\n"), $0; s = h }')"
    [ -z "$c" ] || out="$out"$'\n\n'"${c#$'\n'}"
  fi
  if [ -n "$tpl" ]; then printf '%s\n' "$out"; else printf '%s\n%s\n' "$out" "$facts"; fi
}
pr_summary_file() {  # <plan> -> pr-summary.md beside the run's log; rc 1 when the log cannot be read
  local l
  l="$(reader_log "$1" 2>/dev/null)" || return 1
  printf '%s/pr-summary.md' "${l%/*}"
}
# The title is counted in characters, not bytes.
PR_TITLE_MAX=72
pr_title() {  # <plan> -> the summary's first line `# <title>`, as the title; rc 1, printing the fault, when it is missing, empty or long
  local sum t="" n
  sum="$(pr_summary_file "$1")" || { printf "the run's facts could not be read"; return 1; }
  [ ! -f "$sum" ] || IFS= read -r t < "$sum" || :
  case "$t" in "# "*) t="${t#"# "}" ;; *) t="" ;; esac
  t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  [ -n "$t" ] || { printf 'the summary %s opens with no title: write its first line as `# <the title>`, one idea in %s characters at most' "$sum" "$PR_TITLE_MAX"; return 1; }
  bionic_need width.sh bionic_chars && n="$(bionic_chars "$t")" || { bionic_unloaded lib/width.sh; return 1; }
  [ "$n" -le "$PR_TITLE_MAX" ] \
    || { printf 'the title on the first line of the summary %s is %s characters: shorten it to one idea in %s at most' "$sum" "$n" "$PR_TITLE_MAX"; return 1; }
  printf '%s' "$t"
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

# known-limits-part <row> draws `### Known limits` whole from the standing findings carried
# (`proof_findings_standing`), one bullet per stated sentence (`proof_finding_sentence`), in place of the written
# section: a bullet written by hand is not kept, for a limit a fix removed must leave the entry, and an entry with no
# deferral has none. Committed through `part_target` and `part_land`;
# the run's log gains `ev=published|part=known-limits|commit=<c>|branch=<b>|tree=<t>|by=<row>`. The entry's
# own rows render it (the doc row and the integrate row, pending or active). A deferral with no sentence is refused,
# naming the verb that states it. Nothing owed, or already rendered: exit 0.
#
# known_limits_called <plan> <root>, once a call on a cause is written: the integrate row renders the list again where
# the entry is written, and with no entry nothing is done. A part is no landing, so the entry's numbers stand and no task
# is born. A list that changed is not the one an approved release showed, so that approval is cancelled, to be asked
# again. A render refused is said, and the call stands. `known-limits-part --called` runs it for the bound plan: the hook
# after the person's yes writes their call in a process of its own (lib/acts.sh `_acts_call`), and starts this one.
KL_UNSTATED=""
known_limits_part() {  # <plan> -> the part, heading to its closing blank line; nothing when no deferral is owed.
  # rc 1, KL_UNSTATED naming it, at the first open deferral that states no sentence; rc 2 when the run's facts cannot
  # be read.
  local plan="$1" id s r p t w st n=0 body="" owed
  KL_UNSTATED=""
  owed="$(proof_findings_standing "$plan" 2>/dev/null)" || return 2
  while read -r id s r p t; do
    [ -n "$id" ] || continue
    st="$(proof_finding_sentence "$plan" "$id" "$p")" || return 2
    w="${st%%$'\t'*}"; st="${st#*$'\t'}"
    [ "$w" = carried ] || continue
    if [ -z "$st" ] || [ "$st" = - ]; then KL_UNSTATED="$id"; return 1; fi
    case $'\n'"$body" in *$'\n'"- $st"$'\n'*) continue ;; esac
    body="${body}- ${st}"$'\n'; n=$((n + 1))
  done <<KL_OWED
$owed
KL_OWED
  [ "$n" -gt 0 ] || return 0
  printf '### Known limits\n\n%s\n\n%s\n' \
    "Rendered from the plan's deferred findings, each its stated sentence, in the order they were registered." "$body"
}
poker_verb_known_limits_part() {
  local row kind status head ver tmp n call="bash $HOOK_DIR/session-poker.sh"
  [ "$PV_ID" != --called ] || { plan_verb_open known-limits-part; known_limits_called "$PV_PLAN" "$PV_REPO"; exit 0; }
  if ! plan_verb_id_ok "$PV_ID"; then
    die "REFUSED — '$(clean "$PV_ID")' is not one row id; nothing was rendered." no
    exit 1  # no lift: no row can hold it
  fi
  plan_verb_open known-limits-part
  { bionic_need line.sh line_reviews_commit && _line_load_proof && declare -F proof_findings_standing >/dev/null 2>&1; } \
    || poker_unloaded "lib/line.sh or lib/proof.sh" "known-limits-part $PV_ID"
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
  [ -z "${KL_CALL:-}" ] || { [ -n "$head" ] && git -C "$PT_TREE" show "$head:CHANGELOG.md" 2>/dev/null | /usr/bin/grep "^## $ver " >/dev/null; } || exit 0
  if [ -z "$head" ]; then
    die "REFUSED — $PT_SAID; nothing was rendered."
    exit 2
  fi
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/known-limits-part.XXXXXX")" || poker_unwritten "a temporary directory in ${TMPDIR:-/tmp}" "known-limits-part $PV_ID"
  known_limits_part "$PV_PLAN" > "$tmp/part"; n=$?
  if [ "$n" -eq 2 ]; then
    rm -rf "$tmp"; poker_fold_unread "known-limits-part $PV_ID"
  elif [ "$n" -ne 0 ]; then
    rm -rf "$tmp"
    die "REFUSED — $(clean "$KL_UNSTATED") is deferred with no stated sentence, and the release check refuses a deferral with none: state it, bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$KL_UNSTATED") stated '<sentence>', then render again. Nothing was rendered."
    exit 2
  fi
  n="$(/usr/bin/grep -c '^- ' "$tmp/part" | tr -d ' ')"
  if ! git -C "$PT_TREE" show "${head}:CHANGELOG.md" > "$tmp/old" 2>/dev/null || ! /usr/bin/grep -q "^## ${ver} " "$tmp/old"; then
    rm -rf "$tmp"
    [ "${n:-0}" -gt 0 ] || { say "known-limits-part — nothing to render: the plan owes no deferral."; exit 0; }
    die "REFUSED — CHANGELOG.md on $PT_BRANCH holds no ## $ver entry for the plan's $n deferred sentences; write the entry, then render. Nothing was rendered."
    exit 2
  fi
  line_entry_part "$tmp/old" "$ver" "$tmp/part" 'Known limits' 'The landing numbers' > "$tmp/new"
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
known_limits_called() {
  local id out
  bionic_need units.sh units_rows && bionic_need proof.sh proof_approved || return 0
  id="$(units_rows "$1" 2>/dev/null | awk -F'\t' '$3 == "integrate" && $10 ~ /^(pending|active)$/ { print $1; exit }')"
  [ -n "$id" ] || return 0
  out="$(PV_ID="$id" KL_CALL=1; poker_verb_known_limits_part 2>&1)" \
    || { say "finding-move — the call stands, and the entry's Known limits are not rendered again: ${out#poker: }"; return 0; }
  case "$out" in *' committed '*) printf '%s\n' "$out" ;; *) return 0 ;; esac
  proof_approved "$1" release && proof_approval_cancel "$1" release by=orchestrator || return 0
  say "finding-move — the release was approved over the list as it stood, so that approval is cancelled; ask it again: bash $HOOK_DIR/session-poker.sh release-approval"
}

# release-note [--at <commit>] [--on <instant>] [<plan>] prints the entry's `### The landing numbers` block: one line
# naming the head and the instant, then `landing_report`'s line and rows, `run_counts`'s and `units_growth_said`'s lines
# in a fence, folded over
# the lines written at or before the instant (a line with none is kept), so a block renders the same whenever it is
# rendered again; from release 2.13.0 the fence ends with `release_figures`'s lines. The
# head is the working branch's (`proof_branch_head`), else the checkout's, or --at's; the instant now, or --on's. The
# release check renders it again and holds the entry to it.
  poker_verb_release_note() {
    local at="" on="" arg="" plan root head body counts figs ver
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
    if ! counts="$(run_counts "$plan" "$root" "$on")"; then
      die "REFUSED — the run's counts cannot be folded from its facts, so no block is printed. Run again: bash ${HOOK_DIR}/session-poker.sh release-note $plan --at $head --on $on"
      exit 2
    fi
    counts="$counts"$'\n'"$(units_growth "$plan" 2>/dev/null | units_growth_said | awk 'NR == 1 { print "tasks: " $0; next } { print "own: " $0 }')"
    figs=""
    ver="$(plan_frontmatter_get "$plan" release 2>/dev/null)"
    if [ -n "$ver" ] && bionic_need detect.sh version_compare && [ "$(version_compare "$ver" 2.13.0)" != lag ]; then
      figs="$(release_figures "$plan" "$root" "$head" "$on")" \
        || poker_unread "the run's log, for the entry's figures" "release-note $plan --at $head --on $on"
      figs=$'\n'"$figs"
    fi
    printf '### The landing numbers\n\n`landing-report --rows` at %s on %s:\n\n```\n%s\n%s%s\n```\n' "$head" "$on" "$body" "$counts" "$figs"
    exit 0
  }

# withdraw <row>: an act on the landing queue, easy to undo, so it asks nothing and records who took it
# (`poker_note`). A writer's tree is refused here, an agent at the Bash wall.
poker_verb_queue() {
  local root name rc fix="run it from the project's own checkout, in the session bound to the run." r="$QA_ROW"
  root="$(project_root "$PWD")"
  if bionic_need worktree.sh worktree_marker && name="$(worktree_marker "$PWD")"; then
    die "REFUSED — $VERB is the person's act on the landing queue, and this is $name's tree; nothing was written. Fix: $fix"; exit 1
  fi
  poker_needs_open_run "whose queue to change" "${REPO_REAL:-$root}"
  poker_need line.sh line_withdraw "$VERB $r"
  poker_note "$POKER_RUN_PLAN" "the writer of $r says ready again"
  line_withdraw "$POKER_RUN_PLAN" "$r" "${PK_FIELDS[@]}"
  rc=$?
  case "$rc" in
    0) say "withdraw — $QA_ROW leaves the landing queue and does not land; its check stops at its next look." ;;
    1) die "REFUSED — $QA_ROW landed already; nothing was written. Fix: a landed change leaves the branch by a row that reverts it." no ;;  # no lift: nothing was withdrawn
    3) die "REFUSED — $QA_ROW has no landing on the line; nothing was written. Fix: name a row the queue holds, as sitrep lists it." no ;;  # no lift: nothing was withdrawn
    75) die "REFUSED — a publish held the line past the wait; nothing was written. Fix: run it again." no ;;  # no lift: nothing was withdrawn
    *) poker_unwritten "the $VERB in the run's log (make the record directory beside the plan writable)" "$VERB $QA_ROW" 1 ;;
  esac
  [ "$rc" = 0 ] || exit 1
  poker_undo_say
  exit 0
}

