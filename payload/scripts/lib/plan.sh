#!/bin/bash
# payload/scripts/lib/plan.sh — the one reader of a run's integration branch, its goals and a task's title. Each
# reader returns 0 unless it says otherwise. Needs lib/run.sh; lib/units.sh and lib/proof.sh when loaded, else a
# one-file landing or a whole run reads as not measured. bash 3.2.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

# plan_integration_branch <plan> -> the header's integration branch, its first word, outer quotes dropped.
plan_integration_branch() {
  local plan="${1:-}" ib
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  ib="$(plan_read_header "$plan" integration-branch)" || ib=""
  ib="${ib#integration-branch=}"; ib="${ib%%[[:space:]]*}"
  case "$ib" in [\'\"]*) ib="${ib#?}" ;; esac
  case "$ib" in *[\'\"]) ib="${ib%?}" ;; esac
  printf '%s' "$ib"
  return 0
}

# A goal is declared in the header, never typed: `goals:` lines of `<theme> · <measure> (<reader>)` joined by `;`.
#   landing-report   the queue landings' median under `under <n>m`, or the hand-holds count at or under its number
#   run log          the newest whole run's `Wall: <n>s` under `under <n> min`
#   record/<f>.md    its verdict, plan_goal_verdict
#   <suite> §<name>  its newest verdict in the landing record, green reached, red missed
# No target: unmeasured. Any other reader: unreadable. At wave and epic scale the requirements' themes come first:
# reached when none is pending, oncourse when one is discharged, overdue pending at Step 6 or later, unmeasured with
# none in the matrix. A task-scale plan has one theme, `the run`.

# plan_scale <plan> -> the plan's `scale:`, nothing when it names none.
plan_scale() {
  local plan="${1:-}"
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  plan_frontmatter_get "$plan" scale
  return 0
}

# plan_step_document <plan> <step> -> its card's file: 1 the requirements, 2 the spec, else or not found the plan.
plan_step_document() {
  local plan="${1:-}" docs epic slug rel f k
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  case "${2:-}" in 1) k=requirements ;; 2) k=spec ;; *) printf '%s\n' "$plan"; return 0 ;; esac
  docs="${plan%/*}"; epic="${docs##*/}"; docs="${docs%/*}"; docs="${docs%/*}"
  slug="${plan##*/}"; slug="${slug%.plan.md}"
  rel="$(_run_lines "$plan" | awk -v n="$2" -v k="$k" '
    /^[[:space:]]*```/ { fence = !fence; next }
    fence { next }
    $0 ~ "^[[:space:]]*-[[:space:]]*Step " n ":" && match($0, k ":[ \t]*[^ \t;]+") {
      s = substr($0, RSTART + length(k) + 1, RLENGTH - length(k) - 1); sub(/^[ \t]*/, "", s); print s; exit }')"
  for f in ${rel:+"$docs/$rel"} "$docs/specs/$epic/$slug.$k.md" "$plan"; do
    if [ -f "$f" ]; then printf '%s\n' "$f"; return 0; fi
  done
}

plan_requirements_file() {
  local f; f="$(plan_step_document "${1:-}" 1)"
  [ "$f" = "${1:-}" ] || printf '%s\n' "$f"
}

# plan_step_changed <plan> <step> -> 0 when its approval names its document's sum (`doc=`, or `sum=` for the plan)
# and the document has another; an older approval naming none stays settled. PLAN_STEP_DOC the document,
# PLAN_STEP_WAS that sum, PLAN_STEP_SUM the plan's.
plan_step_changed() {
  local plan="${1:-}" was
  PLAN_STEP_WAS=""; PLAN_STEP_SUM=""; PLAN_STEP_DOC="$(plan_step_document "$plan" "${2:-}")"
  [ -n "$PLAN_STEP_DOC" ] && bionic_need proof.sh proof_facts_at && proof_facts_at "$plan" >/dev/null 2>&1 || return 1
  was="$(_proof_facts_awk -F'|' "$(proof_fact_awk)"'
    ev() == "approval" && line_kv("key") == k { v = line_kv("doc"); u = line_kv("sum"); if (v == "" && p) v = u }
    ev() == "cancel" && line_kv("of") == "approval" && line_kv("key") == k { v = "" }
    END { print v "\t" u }' k="step${2:-}" p="$([ "$PLAN_STEP_DOC" = "$plan" ] && echo 1)")"
  PLAN_STEP_WAS="${was%%$'\t'*}"; PLAN_STEP_SUM="${was#*$'\t'}"
  [ -n "$PLAN_STEP_WAS" ] && [ "$PLAN_STEP_WAS" != "$(cksum < "$PLAN_STEP_DOC")" ]
}

# plan_goal_paragraph <file> -> its `## Goal`'s first paragraph on one line.
plan_goal_paragraph() {
  local f="${1:-}"
  [ -n "$f" ] && [ -f "$f" ] || return 0
  plan_read_section "$f" Goal | awk '
    function clean(s) { gsub(/`/, "", s); gsub(/\t/, " ", s); sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    /^[ \t]*$/ { done = 1 }
    !done { g = g (g == "" ? "" : " ") clean($0) }
    END { if (g != "") print g }'
  return 0
}

# _plan_first_sentence <text> -> the text through its first `. `, else the whole text.
_plan_first_sentence() {
  printf '%s\n' "${1:-}" | awk 'NF { if (match($0, /\. /)) print substr($0, 1, RSTART); else print; exit }'
}

# _plan_matrix_acs <plan> -> `M<TAB><criterion><TAB><state><TAB><serves><TAB><tier>` per criterion, the state discharged,
# waived, refuted or pending. 2 when the run's facts could not be read.
_plan_matrix_acs() {
  local plan="${1:-}" cells rc=0
  # A fold the calling shell holds for this plan is read, never taken again.
  if [ -n "${_PROOF_HELD_PLAN:-}" ] && [ "$_PROOF_HELD_PLAN" = "$plan" ]; then
    cells="$( reader_facts() { proof_facts_read "${_PROOF_HELD_FACTS_FILE:-}" "$_PROOF_FACTS"; }
      reader_cells "$plan" )" || rc=$?
  elif declare -F _proof_ask >/dev/null 2>&1; then cells="$(_proof_ask "$plan" reader_cells "$plan")" || rc=$?
  else cells="$( . "${BASH_SOURCE[0]%/*}/reader.sh" && reader_cells "$plan")" || rc=$?; fi
  case "$rc" in 0) ;; 1) return 0 ;; *) return 2 ;; esac
  printf '%s\n' "$cells" | awk -F'\037' '$1 != "" { print "M\t" $1 "\t" ($3 == "waiver" ? "waived" : $2) "\t" $8 "\t" $4 }'
}

# `_plan_ac_req(id, serves)` -> the requirement: the first `REQ-` of serves, else <req> of `AC-<req>.<n>`, else "".
# PAR_BY is `serves`, `id` or "", PAR_MANY 1 when serves names several.
_PLAN_AC_REQ_AWK='
  function _plan_ac_req(id, sv,    r) {
    PAR_BY = ""; PAR_MANY = 0
    if (match(sv, /REQ-[A-Za-z0-9]+/)) {
      r = substr(sv, RSTART + 4, RLENGTH - 4); PAR_BY = "serves"
      if (substr(sv, RSTART + RLENGTH) ~ /REQ-[A-Za-z0-9]/) PAR_MANY = 1
      return r
    }
    r = id
    if (sub(/^AC-/, "", r) && index(r, ".")) { sub(/\.[^.]*$/, "", r); if (r != "") { PAR_BY = "id"; return r } }
    return ""
  }'

# _plan_task_theme <plan> -> `the run<TAB><REQ ids><TAB><opener>`: the `### REQ-` headings with a matrix row, or the
# REQs the rows name when there is no heading; the opener is the first sentence of the plan's Goal.
_plan_task_theme() {
  local plan="$1" q f ids heads goal acs
  q="$(plan_requirements_file "$plan")"
  for f in "$q" "$plan"; do
    heads="$([ -z "$f" ] || _run_lines "$f" | awk '
      /^[[:space:]]*```/ { fence = !fence; next }
      fence { next }
      /^### REQ-/ { id = substr($0, 9); if (match(id, /^[A-Za-z0-9]+/)) print "R\t" substr(id, 1, RLENGTH) }')"
    [ -z "$heads" ] || break
  done
  acs="$(_plan_matrix_acs "$plan")" || return 2
  ids="$({ printf '%s\n' "$heads"; printf '%s\n' "$acs" | awk -F'\t' "$_PLAN_AC_REQ_AWK"'NF { r = _plan_ac_req($2, $4); if (r != "") print "M\t" r }'; } | awk -F'\t' '
    $1 == "R" { if (!($2 in rs)) { rs[$2] = 1; ro[++rn] = $2 }; next }
    $1 == "M" { if (!($2 in ms)) { ms[$2] = 1; mo[++mn] = $2 } }
    END { if (rn) { for (i = 1; i <= rn; i++) if (ro[i] in ms) printf "%s%s", (c++ ? " " : ""), ro[i] }
          else { for (i = 1; i <= mn; i++) printf "%s%s", (i > 1 ? " " : ""), mo[i] }
          if (c || (!rn && mn)) print "" }')"
  [ -n "$ids" ] || return 0
  goal="$(_plan_first_sentence "$(plan_goal_paragraph "$plan")")"
  printf 'the run\t%s\t%s\n' "$ids" "$goal"
}

# plan_themes <plan> -> `<theme><TAB><REQ ids><TAB><opener>` per `## ` section of the requirements file holding a
# REQ, in order; the opener is the first sentence under the heading. At task scale, `_plan_task_theme`.
plan_themes() {
  local plan="${1:-}" q
  case "$(plan_scale "$plan")" in
    wave|epic) ;;
    # facts that could not be read leave the one theme, unmeasured
    task) _plan_task_theme "$plan" || printf 'the run\t\t\n'; return 0 ;;
    *) return 0 ;;
  esac
  q="$(plan_requirements_file "$plan")"
  [ -n "$q" ] || return 0
  _run_lines "$q" | awk '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    /^[[:space:]]*```/ { fence = !fence; next }
    fence { next }
    /^## / { h = substr($0, 4); sub(/[ \t]+$/, "", h); oh = 1; next }
    /^#/ { oh = 0 }
    /^### REQ-/ && h != "" {
      id = substr($0, 9); if (!match(id, /^[A-Za-z0-9]+/)) next; id = substr(id, 1, RLENGTH)
      if (!(h in seen)) { seen[h] = 1; ord[++n] = h }
      ids[h] = ids[h] (ids[h] == "" ? "" : " ") id; next }
    oh && h != "" && $0 ~ /[^ \t]/ {
      oh = 0; t = $0; gsub(/`/, "", t); gsub(/\t/, " ", t); t = trim(t)
      if (match(t, /\. /)) t = substr(t, 1, RSTART)
      if (!(h in op)) op[h] = t }
    END { for (i = 1; i <= n; i++) print ord[i] "\t" ids[ord[i]] "\t" op[ord[i]] }'
  return 0
}

# _plan_theme_reads <plan> -> `<state><TAB><theme><TAB><measure><TAB><reading>[<TAB><opener>]` per theme, then a
# `mapping<TAB><line>[<TAB><ids>]` row per way a criterion was mapped short of its Requirement cell.
_plan_theme_reads() {
  local plan="$1" themes cur acs
  themes="$(plan_themes "$plan")"
  [ -n "$themes" ] || [ "$(plan_scale "$plan")" = task ] || return 0
  # facts that could not be read measure no theme
  cur=""; acs=""
  if declare -F _fill_current_load >/dev/null 2>&1; then fill_current_forget; _fill_current_load "$plan" && cur="$_FILL_CURRENT_VALUE"; fi
  if fill_place_unread "$plan" 2>/dev/null || ! acs="$(_plan_matrix_acs "$plan")"; then
    printf '%s\n' "$themes" | awk -F'\t' 'NF { print "unmeasured\t" $1 "\t\tthe run'"'"'s facts could not be read" }'; return 0
  fi
  { printf '%s\n' "$themes" | awk -F'\t' 'NF { print "T\t" $1 "\t" $2 "\t" $3 }'
    printf '%s\n' "$acs"
  } | awk -F'\t' -v cur="$cur" "$_PLAN_GOAL_MEASURE_AWK$_PLAN_AC_REQ_AWK"'
    $1 == "T" { n++; nm[n] = $2; fr[n] = $4; k[n] = split($3, r, " "); for (i = 1; i <= k[n]; i++) { own[r[i]] = n; rq[n, i] = r[i] }; next }
    $1 == "M" { req = _plan_ac_req($2, $4)
      if (PAR_MANY) many++
      if (PAR_BY == "id") byid++
      else if (PAR_BY == "") { unm++; un = un (un == "" ? "" : " ") $2; next }
      t = own[req]; if (!t) next
      y = ($5 == "T4"); tot[t, y]++
      if ($3 == "discharged") d[t, y]++; else if ($3 == "waived") w[t, y]++; else { p[t]++; op[t, req] = 1 } }
    END {
      step = cur; sub(/[^0-9].*$/, "", step)
      for (t = 1; t <= n; t++) {
        m = (tot[t, 0] || !tot[t, 1]) ? goal_measure(d[t, 0], tot[t, 0], w[t, 0]) : ""
        if (tot[t, 1]) m = m (m == "" ? "" : "; ") "yours, counted apart: " goal_measure(d[t, 1], tot[t, 1], w[t, 1])
        f = (fr[t] != "" ? "\t" fr[t] : "")
        if (!(tot[t, 0] + tot[t, 1])) { print "unmeasured\t" nm[t] "\t" m "\tthe matrix holds none of its criteria" f; continue }
        if (!p[t]) { print "reached\t" nm[t] "\t" m "\tnone open" f; continue }
        o = ""; c = 0
        for (i = 1; i <= k[t]; i++) if ((t, rq[t, i]) in op) { c++; if (c <= 2) o = o (c > 1 ? ", " : "") "REQ-" rq[t, i] }
        print ((step != "" && step + 0 >= 6) ? "overdue" : (d[t, 0] + d[t, 1] ? "oncourse" : "pending")) "\t" nm[t] "\t" m "\t" goal_open(o, c - 2) f }
      if (byid) print "mapping\tmapped by id: " byid " criteria name no requirement in the Requirement cell, read by their dotted id"
      if (many) print "mapping\tread as the first: " many " rows serve several requirements"
      if (unm) print "mapping\tnot mapped: " unm " criteria name no requirement and no dotted id: write the requirement in the Requirement cell of each row under ## Test design\t" un
    }'
}

# plan_goals <plan> -> `<theme><TAB><measure><TAB><reader>` per declared goal, the reader `-` when none.
plan_goals() {
  local plan="${1:-}"
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  plan_read_header "$plan" goals all | awk '
    { v = substr($0, 7)
      n = split(v, g, /;/)
      for (i = 1; i <= n; i++) {
        s = g[i]; gsub(/^[ \t]+|[ \t]+$/, "", s); if (s == "") continue
        j = index(s, " · "); if (j == 0) { t = s; m = "" } else { t = substr(s, 1, j - 1); m = substr(s, j + length(" · ")) }
        r = "-"
        if (match(m, /[ \t]*\([^()]*\)$/)) { r = substr(m, RSTART, RLENGTH); m = substr(m, 1, RSTART - 1); sub(/^[ \t]*\(/, "", r); sub(/\)$/, "", r) }
        print t "\t" m "\t" r
      }
    }'
  return 0
}

# plan_goal_slug <theme> -> lower case, each run of other characters one `-`, none at either end.
plan_goal_slug() {
  printf '%s\n' "${1:-}" | LC_ALL=C awk '{ s = tolower($0); gsub(/[^a-z0-9._]+/, "-", s); gsub(/^-+|-+$/, "", s); print s }'
}

# plan_one_file_median <plan> <landing report> -> `<median minutes><TAB><landings>` over the queue landings whose
# task's Files cell names one path outside the record tree.
plan_one_file_median() {
  local plan="${1:-}" rep="${2:-}"
  bionic_need fields.sh line_field_v
  { printf '%s\n' "$rep" | awk "$_LINE_FIELDS_AWK"'NR > 1 && $2 == "queue" && (m = line_kv("minutes")) != "" && m != "-" { print "L\t" $1 "\t" m }'
    declare -F units_rows >/dev/null 2>&1 && units_rows "$plan" 2>/dev/null | awk -F'\t' '{ print "R\t" $1 "\t" $9 }'
  } | awk -F'\t' '
    $1 == "R" { n = split($3, a, ","); c = 0
      for (i = 1; i <= n; i++) { x = a[i]; gsub(/^[ \t`]+|[ \t`]+$/, "", x)
        if (x == "" || x == "—" || x == "-" || tolower(x) == "none" || index(x, ".bionic/") == 1) continue; c++ }
      one[$2] = (c == 1); next }
    $1 == "L" { k++; id[k] = $2; mn[k] = $3 + 0 }
    END {
      for (i = 1; i <= k; i++) if (one[id[i]]) v[++m] = mn[i]
      if (m == 0) exit
      for (i = 2; i <= m; i++) { t = v[i]; for (j = i - 1; j >= 1 && v[j] > t; j--) v[j + 1] = v[j]; v[j + 1] = t }
      d = (m % 2) ? v[(m + 1) / 2] : (v[m / 2] + v[m / 2 + 1]) / 2
      printf "%.1f\t%d\n", d, m }'
}

# plan_goal_status <state> -> the words every surface prints for a goal's state.
plan_goal_status() {
  case "${1:-}" in
    reached) printf 'met\n' ;;
    missed|overdue) printf 'not met\n' ;;
    oncourse) printf 'on course\n' ;;
    unreadable) printf 'unreadable\n' ;;
    *) printf 'not measured\n' ;;
  esac
}

# The grammar of a theme's measure and reading.
_PLAN_GOAL_MEASURE_AWK='
  function goal_measure(d, n, w) { return (d + 0) " of " (n + 0) " criteria discharged" (w ? ", " w " waived" : "") }
  function goal_open(o, more) { return "open: " o (more > 0 ? " and " more " more" : "") }
  function goal_join(m, r) {
    if (r == "not measured") r = ""
    if (m != "" && r != "") return m " — " r
    return (m != "") ? m : ((r != "") ? r : "-")
  }'

# goal_digits <text> -> each whole word zero to twenty as its number.
_PLAN_GOAL_NUMBER_AWK='
  function goal_digits(s,   o, w, i, n, t) {
    if (!GD_N) { n = split("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty", t, " ")
      for (i = 1; i <= n; i++) GD[t[i]] = i - 1; GD_N = 1 }
    while (match(s, /[A-Za-z0-9]+/)) { w = substr(s, RSTART, RLENGTH); o = o substr(s, 1, RSTART - 1) ((w in GD) ? GD[w] : w); s = substr(s, RSTART + RLENGTH) }
    return o s
  }'

# plan_goal_measure <measure> <reading> -> `<measure> — <reading>`, the measure alone when not measured, else `-`.
plan_goal_measure() {
  PGM_M="${1:-}" PGM_R="${2:-}" awk "$_PLAN_GOAL_MEASURE_AWK"'BEGIN { print goal_join(ENVIRON["PGM_M"], ENVIRON["PGM_R"]) }'
}

# plan_cut <text> -> PLAN_CUT_HEAD through the first `. ` (`e.g. a` ends a sentence), PLAN_CUT_REST after it; 1, the
# whole text in PLAN_CUT_HEAD, when none.
plan_cut() {
  local t="${1:-}"
  PLAN_CUT_HEAD="$t"; PLAN_CUT_REST=""
  case "$t" in *". "*) ;; *) return 1 ;; esac
  PLAN_CUT_HEAD="${t%%". "*}."; PLAN_CUT_REST="${t#*". "}"
}

# plan_task_title <Tasks cell> -> its first sentence (plan_cut), else up to its first ` · `, no closing `.`, trimmed;
# else the whole cell trimmed.
plan_task_title() {
  local t="${1:-}" w
  if plan_cut "$t"; then t="$PLAN_CUT_HEAD"
  else case "$t" in *" · "*) t="${t%%" · "*}" ;; esac
  fi
  t="${t%.}"
  t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  if [ -z "$t" ]; then w="${1:-}"; w="${w#"${w%%[![:space:]]*}"}"; t="${w%"${w##*[![:space:]]}"}"; fi
  printf '%s' "$t"
}

# plan_goals_read <plan> <landing record> <landing report> -> `<state><TAB><theme><TAB><measure><TAB><reading>` per
# goal, the themes first.
plan_goals_read() {
  local plan="${1:-}" rec="${2:-}" rep="${3:-}" recdir docs t m r st rd tgt v n line ev f h s hs hrow hu hst
  bionic_need fields.sh line_field_v
  recdir="${rec%/*}"; docs="${recdir%/*}"; docs="${docs%/*}"
  _plan_theme_reads "$plan"
  while IFS='	' read -r t m r; do
    [ -n "$t" ] || continue
    st=unmeasured; rd=""
    tgt="$(printf '%s\n' "$m" | awk "$_PLAN_GOAL_NUMBER_AWK"'{ $0 = goal_digits($0) } match($0, /under [0-9]+(\.[0-9]+)? ?(m|min|minutes)([^a-z]|$)/) { s = substr($0, RSTART + 6); sub(/[^0-9.].*/, "", s); print s + 0; exit }')"
    case "$r" in
      *landing-report*)
        case "$t $m" in *[Hh]and-hold*) r=hand-holds ;; esac ;;
    esac
    case "$r" in
      hand-holds)
        tgt="$(printf '%s\n' "$m" | awk "$_PLAN_GOAL_NUMBER_AWK"'{ s = goal_digits(tolower($0)) } s ~ /^(none|no)([^a-z]|$)/ { print 0; exit } match(s, /[0-9]+/) { print substr(s, RSTART, RLENGTH) + 0; exit }')"
        if [ -z "$tgt" ]; then rd="the measure names no target count"
        elif ! declare -F hand_holds_window >/dev/null 2>&1 || ! declare -F hand_holds_report >/dev/null 2>&1; then rd="the hand-holds count is not loaded"
        else
          h="$(project_root "${plan%/*}" 2>/dev/null)"
          # read into a variable first: a here-string would run the call under the tab IFS
          v="$(hand_holds_window "$plan")"
          IFS='	' read -r hs hu hst <<< "$v"
          [ "$hs" != - ] || hs=""
          [ "$hst" = delivered ] || hu=""
          v="$(hand_holds_report "$rec" "$h" "$plan" ${hs:+--since "$hs"} ${hu:+--until "$hu"} | awk "$_LINE_FIELDS_AWK"'(t = line_kv("total")) != "" { print t + 0; exit }')"
          if [ -z "$v" ]; then rd="the hand-holds report printed no total"
          else
            st="$(awk -v a="$v" -v b="$tgt" 'BEGIN { print (a + 0 <= b + 0) ? "reached" : "missed" }')"
            rd="$v hand-hold$([ "$v" = 1 ] || echo s) from $([ -n "$hs" ] && echo "the plan's approval" || echo "the first line")"
            if [ "$hst" = delivered ]; then rd="$rd to delivery ($hu)"; else rd="$rd to now: the run is not delivered"; fi
          fi
        fi ;;
      *landing-report*)
        if [ -z "$tgt" ]; then rd="the measure names no target in minutes"
        else
          case "$m" in
            *one-file*) v="$(plan_one_file_median "$plan" "$rep")"; s="one-file " ;;
            *) v="$(printf '%s\n' "$rep" | awk "$_LINE_FIELDS_AWK"'NR > 1 && $2 == "queue" && (m = line_kv("minutes")) != "" && m != "-" { n++; x[n] = m + 0 }
                 END { if (!n) exit; for (i = 2; i <= n; i++) { t = x[i]; for (j = i - 1; j >= 1 && x[j] > t; j--) x[j + 1] = x[j]; x[j + 1] = t }
                       printf "%.1f\t%d\n", (n % 2) ? x[(n + 1) / 2] : (x[n / 2] + x[n / 2 + 1]) / 2, n }')"; s="" ;;
          esac
          if [ -z "$v" ]; then rd="no ${s}landing yet"
          else
            n="${v#*	}"; v="${v%%	*}"
            st="$(awk -v a="$v" -v b="$tgt" 'BEGIN { print (a + 0 < b + 0) ? "reached" : "missed" }')"
            rd="the ${s}median is $(awk -v a="$v" 'BEGIN { printf "%d", a + 0.5 }') min over $n landing$([ "$n" = 1 ] || echo s)"
          fi
        fi ;;
      *'run log'*)
        line=""; declare -F proof_last_line >/dev/null 2>&1 && line="$(proof_last_line "$plan" regression 2>/dev/null)"
        ev="$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^evidence=//p' | head -1)"
        h="$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^head=//p' | head -1)"
        if [ -z "$line" ]; then rd="no whole run on record"
        elif [ -z "$tgt" ]; then rd="the measure names no target in minutes"
        else
          v=""; ! bionic_need past.sh past_wall || v="$(past_wall "$docs/$ev")" || v=""
          v="${v%% *}"
          if [ -z "$v" ]; then rd="the whole run's log holds no time"
          else
            v=$(( (v + 30) / 60 ))
            st="$(awk -v a="$v" -v b="$tgt" 'BEGIN { print (a + 0 < b + 0) ? "reached" : "missed" }')"
            rd="the whole run took $v min at ${h:0:8}"
          fi
        fi ;;
      *record/*.md*)
        _plan_goal_record "$r"; f="$PLAN_GOAL_RECORD"
        if [ -f "$recdir/${f#record/}" ]; then f="$recdir/${f#record/}"; elif [ -f "$docs/$f" ]; then f="$docs/$f"; else f=""; fi
        if [ -z "$f" ]; then rd="no record yet"
        elif v="$(plan_goal_verdict "$f")"; then st="$v"; rd="the record says $v"
        else rd="the record holds no verdict yet"
        fi ;;
      *' §'*)
        s="${r%% §*}"; s="${s##* }"; case "$s" in *.test.sh) ;; *) s="$s.test.sh" ;; esac
        bionic_need reader.sh reader_kept_read
        v="$(reader_kept_read "$rec" state -v s="${s##*/}" '$1 == "gr" && line_kv("suite") == s { print line_kv("result") "\t" substr(line_kv("commit"), 1, 8) }' 2>/dev/null)"
        case "${v%%	*}" in
          green) st=reached; rd="$s green at ${v#*	}" ;;
          red) st=missed; rd="$s red at ${v#*	}" ;;
          *) rd="$s not run on the line yet" ;;
        esac ;;
      *) st=unreadable
         rd="the sitrep reads no measure of this form: name a record/<file>.md with a verdict: line, a <suite> §<section>, the run log, the landing report or the hand-holds count" ;;
    esac
    printf '%s\t%s\t%s\t%s\n' "$st" "$t" "$m" "$rd"
  done <<PLAN_GOALS_EOF
$(plan_goals "$plan")
PLAN_GOALS_EOF
  return 0
}

# _plan_goal_record <reader> -> PLAN_GOAL_RECORD, the record/<path>.md it names; 1 for another reader.
_plan_goal_record() {
  local re='record/[^ ()]+\.md'
  PLAN_GOAL_RECORD=""
  case "${1:-}" in *landing-report*|*'run log'*) return 1 ;; esac
  [[ "${1:-}" =~ $re ]] || return 1
  PLAN_GOAL_RECORD="${BASH_REMATCH[0]}"
}

# plan_goal_verdict <record> -> `reached` or `missed`; 1 no verdict line, 2 no file. A record may say met or not met.
plan_goal_verdict() {
  [ -f "${1:-}" ] || return 2
  awk 'BEGIN { r = 1 } { s = tolower($0) } s ~ /^(verdict|result):[ \t]*(reached|missed|pass|fail|met|not met)/ {
    sub(/^[a-z]+:[ \t]*/, "", s); print (s ~ /^(reached|pass|met)/) ? "reached" : "missed"; r = 0; exit } END { exit r }' "$1"
}

# plan_record_judge <AC> <its approved Test cell> <record> -> `<head> TAB <target> TAB <measured>` of a record whose five
# lines prove <AC>; 1 with why not. The figures are compared here, never taken from its `result:`. The cell states its
# target in prose, so its spellings are read; none, two, or one under a "not" is compared with nothing.
plan_record_judge() {
  PRJ_AC="$1" PRJ_CELL="$2" PRJ_W="$(plan_goal_verdict "$3")" LC_ALL=C awk '
    function no(w) { if (why == "") why = w }
    function plain(s) {
      s = tolower(s); gsub(/[`*]/, "", s)
      while (match(s, /[0-9],[0-9][0-9][0-9]([^0-9]|$)/)) s = substr(s, 1, RSTART) substr(s, RSTART + 2)
      return s
    }
    function number(s) { VAL = s + 0; sub(/^-?[0-9.]+ */, "", s); UNIT = s }
    # targets(s) -> how many comparisons s states; OP, VAL and UNIT the last, the word after its number.
    function targets(s,   n, w, a, b, had) {
      s = plain(s)
      gsub(/(no|not) (more|higher|greater|longer) than|at or (under|below)|up to|<=|≤/, "at most", s)
      gsub(/(no|not) (less|fewer|lower) than|at or (over|above)|>=|≥/, "at least", s)
      gsub(/(less|fewer|lower) than|below/, "under", s); gsub(/(more|higher|greater) than|above/, "over", s)
      while (match(s, /-?[0-9][0-9.]*( [a-z%]+)? or (under|less|fewer|lower|over|more|higher)/)) {
        b = substr(s, 1, RSTART - 1); w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); split(w, a, " or ")
        s = b (a[2] ~ /^(over|more|higher)$/ ? "at least " : "at most ") a[1] s
      }
      for (b = ""; match(s, /(at most|at least|under|over) -?[0-9]+(\.[0-9]+)?( ?[a-z%]+)?/); b = b w) {
        b = b substr(s, 1, RSTART - 1); w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        if (b ~ /[a-z]$/ || s ~ /^[.,-]?[0-9]/ || (w in had)) continue
        had[w] = 1; if (b ~ /(^|[^a-z])(no|not|never|none|nothing)( [^.;:,]*)?$/) n++
        n++; match(w, / -?[0-9]/); OP = substr(w, 1, RSTART - 1); number(substr(w, RSTART + 1))
      }
      return n + 0
    }
    /^(criterion|head|target|measured|result):/ {
      k = $0; sub(/:.*/, "", k); if (k in v) no("gives " k ": twice")
      v[k] = $0; sub(/^[^:]*:[ \t]*/, "", v[k]); sub(/[ \t\r]+$/, "", v[k])
    }
    END {
      ac = ENVIRON["PRJ_AC"]; n = split("criterion head target measured result", key, " ")
      for (i = 1; i <= n; i++) if (v[key[i]] == "") no("carries no " key[i] ": line")
      if (v["criterion"] != ac) no("names the criterion " v["criterion"] ", not " ac)
      t = v["target"]; if (targets(t) != 1 || plain(t) !~ /^[a-z<>=≤≥ ]+ -?[0-9]+(\.[0-9]+)?( ?[a-z%]+)?$/)
        no("gives the target \"" t "\", which cannot be compared: write at most, at least, under or over, and one number")
      op = OP; x = VAL; u = UNIT; n = ENVIRON["PRJ_CELL"]; if (i = index(n, " → ")) n = substr(n, i)
      i = targets(n); if (i != 1) no("has no approved target to meet: the Test design row of " ac " states " (i ? "more than one, or one in the negative" : "none"))
      if (op != OP || x != VAL || (u != UNIT && (u != "" || UNIT ~ /^(ms|s|secs?|seconds?|m|mins?|minutes?|h|hours?|days?|%|percent|[kmg]?i?b|bytes?)$/)))
        no("gives the target \"" t "\", and the approved Test design row says " OP " " VAL (UNIT == "" ? "" : " " UNIT))
      m = plain(v["measured"]); ok = m ~ /^-?[0-9]+(\.[0-9]+)?( ?[a-z%]+)?$/; number(m)
      if (!ok || UNIT != u) no("gives the measured value \"" v["measured"] "\", which cannot be compared with its target: write one number, in the unit of the target")
      met = op == "at most" ? VAL <= x : op == "at least" ? VAL >= x : op == "under" ? VAL < x : VAL > x
      if (met != (ENVIRON["PRJ_W"] == "reached")) no("says result: " v["result"] ", and its measured " v["measured"] " " (met ? "meets" : "misses") " the target " t)
      if (!met) no("misses its target: measured " v["measured"] ", target " t)
      if (why != "") { print why; exit 1 }
      print v["head"] "\t" t "\t" v["measured"]
    }' "$3"
}

# plan_goal_records <plan> -> `<theme><TAB>record/<path>` per goal read from a record.
plan_goal_records() {
  local t m r
  while IFS='	' read -r t m r; do
    [ -n "$t" ] && _plan_goal_record "$r" && printf '%s\t%s\n' "$t" "$PLAN_GOAL_RECORD"
  done <<PLAN_GOALS_EOF
$(plan_goals "${1:-}")
PLAN_GOALS_EOF
  return 0
}
