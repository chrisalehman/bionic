#!/bin/bash
# payload/scripts/lib/reader.sh — the one reader of a run's log, `<docs>/record/<plan name>/run.log`.
#   reader_main <plan> <question> [args]   answers one question of the closed list.
# `reader_facts` folds lines into facts, in the order last set: lines equal but for `at=` are one (save a step or
# approval given again, and timed hands); a later line with the same `reader_identity` fields replaces the earlier;
# a discarded verdict replaces none; `cancel` retracts what it names. A question's form is `yes` (exit alone),
# `value` (`key=value` lines), `list` (facts) or `raw` (the log's own lines, read before any fold). An unknown question, no plan or a missing argument exits 2. bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
_READER_LIB_DIR="$( cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P )"
# shellcheck source=/dev/null
. "$_READER_LIB_DIR/fields.sh"
# Its callers find the landing library loaded through it.
bionic_need line.sh line_answers_v3
# The record's field reader; `ev()` is a line's event.
_READER_AWK="${_LINE_FIELDS_AWK}"'
function ev() { return line_kv("ev") }
function is_pr() { return ev() == "published" && line_kv("part") == "pr" }
'

READER_QUESTIONS=""
reader_question() {  # <name> <yes|value|list|raw> <function>
  READER_QUESTIONS="${READER_QUESTIONS} $1:$2:$3"
}
READER_IDENTITY=""
reader_identity() {  # <event type> <field>… -> the fields naming one fact
  local t="$1"; shift
  READER_IDENTITY="${READER_IDENTITY} ${t}=$(printf '%s,' "$@")"
}
reader_identity step n
reader_identity approval key
# `ac=`, `scope=` and `point=` keep two proofs at one head apart.
reader_identity proof kind head question ac scope point
reader_identity ask key round
# `part=` tells a release part from a row's landing at the same commit.
reader_identity published row commit part

# The record's name, the one rule: the plan's file name less .plan.md; an `epic.plan.md` is named for its folder.
_reader_slug() {  # <plan folder, resolved> <file name> -> READER_SLUG
  READER_SLUG="${2%.plan.md}"
  [ "$2" = epic.plan.md ] || return 0
  case "${1%/*}" in */plans|plans) READER_SLUG="${1##*/}" ;; esac
}
reader_slug() {  # <plan> -> its record name; 1 for none
  local d="." n="${1##*/}"
  case "$1" in */*) d="${1%/*}" ;; esac
  [ "$n" != epic.plan.md ] || d="$(cd "$d" 2>/dev/null && pwd -P)" || d="${1%/*}"
  _reader_slug "$d" "$n"; [ -n "$READER_SLUG" ] || return 1
  printf '%s' "$READER_SLUG"
}

# The record is `<docs>/record/<name>/` for a plan in plans/ or incidents/ or one folder below; else none.
reader_record() {  # <plan> -> its record directory; 2 no run's plan; above 2 the lookup died
  local name="${1##*/}" dir up rc
  case "$name" in *.md) ;; *) return 2 ;; esac
  # Above 2 is a lookup that died, so a caller can tell "no record" from "not looked up".
  case "$1" in */*) dir="${1%/*}"; dir="${dir:-/}" ;; *) dir=. ;; esac
  dir="$(cd "$dir" 2>/dev/null && pwd -P)" || { rc=$?; [ "$rc" -gt 2 ] || rc=2; return "$rc"; }
  _reader_slug "$dir" "$name"; up="${dir%/*}"
  case "${up##*/}" in plans|incidents) dir="$up" ;;
    *) case "${dir##*/}" in plans|incidents) ;; *) return 2 ;; esac ;; esac
  # An archived plan's record stays where its origin file points.
  case "$dir" in */.bionic/*)
    [ -f "${dir%/.bionic/*}/origin" ] && IFS= read -r up < "${dir%/.bionic/*}/origin" && [ -n "$up" ] && bionic_need roots.sh docs_root \
      && { printf '%s/record/%s\n' "$(docs_root "$up")" "$READER_SLUG"; return 0; } ;;
  esac
  printf '%s/record/%s\n' "${dir%/*}" "$READER_SLUG"
}

# _reader_lost <plan> -> 0 when its record holds a file and no log stands, or it is archived and has none.
_reader_lost() {
  local rec f
  rec="$(reader_record "$1")" || return 1
  [ ! -e "$(reader_log_in "$rec")" ] && bionic_need log.sh log_file && ! log_file "$(reader_log_in "$rec")" || return 1
  if [ -d "$rec" ]; then for f in "$rec"/* "$rec"/.[!.]*; do [ -e "$f" ] && return 0; done; fi
  _reader_archived "$1"
}
# _reader_archived <plan> -> 0 when the plan lies under its archive root: the header's, else $HOME/bionic-archive.
_reader_archived() {
  local a d="${1%/*}"
  case "$1" in */*) ;; *) d=. ;; esac
  d="$(cd "$d" 2>/dev/null && pwd -P)" || return 1
  a="$(plan_read_header "$1" archive-root 2>/dev/null)"; a="${a#archive-root=}"
  case "$a" in /*) ;; *) a="${HOME:-/nonexistent}/bionic-archive" ;; esac
  a="$(cd "$a" 2>/dev/null && pwd -P)" || return 1
  case "$d/" in "$a"/*) return 0 ;; esac
  return 1
}

reader_log_in() {  # <record directory> -> its run log path
  printf '%s/run.log\n' "${1%/}"
}
reader_log() {  # <plan> -> its run log path; exits as reader_record
  local rec
  rec="$(reader_record "${1:-}")" || return
  reader_log_in "$rec"
}

# A run is its log; no log, no event.
reader_events() {  # <plan> -> the run's lines in written order; 2 no plan
  [ -z "${BIONIC_COUNT:-}" ] || printf 'log reader_events\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  local log
  [ -f "${1:-}" ] || return 2
  log="$(reader_log "$1")" || return 2
  reader_lines "$log" reader_events
}
reader_size() { local n; n="$(wc -c < "$1")" && printf '%s' "${n//[!0-9]/}"; }  # <run log> -> its bytes
# reader_lines <run log> [<counted as>] -> its lines, from lib/log.sh `log_file`'s file: the log's one read by path.
reader_lines() {
  bionic_need log.sh log_file && log_file "$1" || return 0
  [ -z "${BIONIC_COUNT:-}" ] || log_count_bytes "${2:-reader_lines}" "$_LOG_FILE"
  cat "$_LOG_FILE"
}

_READER_FACTS_AWK='
  function rf_ids(s,   a, n, i, e) { n = split(s, a, " "); for (i = 1; i <= n; i++) { e = index(a[i], "="); idk[substr(a[i], 1, e - 1)] = substr(a[i], e + 1) } }
  # A body is its fields in name order, less ev, at and the of of a cancel; the order is worked out once a line shape.
  function rf(l,   F, f, key, n, nk, i, j, e, k, t, body, named, id, m, ik, x, sig) {
    n = split(l, F, "|"); if (F[1] != "run/v1") return
    for (i = 2; i <= n; i++) {
      e = index(F[i], "="); if (e < 2) continue
      k = substr(F[i], 1, e - 1); if (k in f) continue
      f[k] = substr(F[i], e + 1); key[++nk] = k; sig = sig "|" k
    }
    t = f["ev"]; if (t == "") return
    if (t == "cancel") sig = sig "|"
    if (!(sig in RF_ORD)) {
      for (i = 2; i <= nk; i++) for (j = i; j > 1 && key[j - 1] > key[j]; j--) { k = key[j]; key[j] = key[j - 1]; key[j - 1] = k }
      x = ""; for (i = 1; i <= nk; i++) if (key[i] != "ev" && key[i] != "at" && !(t == "cancel" && key[i] == "of")) x = x "|" key[i]
      RF_ORD[sig] = substr(x, 2) }
    m = split(RF_ORD[sig], key, "|"); for (i = 1; i <= m; i++) body = body "|" key[i] "=" f[key[i]]
    x = ""
    named = (t == "cancel") ? f["of"] : t
    id = named
    if (named in idk) { m = split(idk[named], ik, ","); for (i = 1; i < m; i++) id = id SUBSEP ik[i] "=" f[ik[i]] }
    else id = id SUBSEP body
    if (t == "tree" && f["at"] == "") id = id SUBSEP body
    # two review records are two readings
    if (named == "proof" && f["kind"] == "review") id = id SUBSEP "evidence=" f["evidence"]
    # a counted hand is one fact, a timed one keyed by its time; a cancel hits each
    if (t == "hand" && f["n"] != "") id = t SUBSEP "n"
    else if (t == "hand" && f["at"] != "") { act[id SUBSEP "at=" f["at"]] = id; id = id SUBSEP "at=" f["at"] }
    if (t == "cancel" && named == "hand") for (x in live) if (act[x] == id) delete live[x]
    if (t == "cancel") { delete live[id]; return }
    # a discarded run was killed, not judged: the verdict that stood stays
    if (t == "verdict" && f["result"] == "discarded" && (id in live)) return
    # a step or approval given again stands at its new place
    if ((named == "step" || named == "approval") && (id in live) && fact[id] == body) delete live[id]
    if ((id in live) && fact[id] == body) return
    live[id] = 1; fact[id] = body; type[id] = t; stamp[id] = f["at"]; place[id] = ++seq
  }
  function rf_line(id) { return "run/v1|ev=" type[id] fact[id] "|at=" stamp[id] }
  function rf_hot(   p, id, m, bf, i) {
    split("", ord); for (id in live) ord[place[id]] = id
    for (p = 1; p <= seq; p++) if (p in ord) {
      id = ord[p]
      if (type[id] == "step") RF_HS = rf_line(id)
      else if (type[id] == "abandon") RF_HG = 1
      else if (type[id] == "approval") { m = split(fact[id], bf, "|"); for (i = 1; i <= m; i++) if (index(bf[i], "key=") == 1) { RF_HK = RF_HK substr(bf[i], 5) "|"; break } }
    }
  }
  function rf_print(o,   p) { for (p = 1; p <= seq; p++) if (p in ord) { if (o == "") print rf_line(ord[p]); else print rf_line(ord[p]) > o } }'
reader_facts() {  # <plan> [<index: - or a file> [<key>]] -> the standing facts
  # `-` overlays pending lines. The step and approvals index: with `-` it replaces the facts, led by `hot/v1`; with a
  # file it is written there, led by <key>, ended by `hot/v1`.
  [ -z "${BIONIC_COUNT:-}" ] || { if [ "${1:-}" = - ]; then printf 'overlay reader_facts\n'; else printf 'fold reader_facts\n'; fi; } 2>/dev/null >>"$BIONIC_COUNT" || :
  reader_events "$1" | READER_HOT_KEY="${3:-}" awk -F'|' -v ids="$READER_IDENTITY" -v hot="${2:-}" "$_READER_FACTS_AWK"'
    BEGIN { rf_ids(ids) } { rf($0) }
    END {
      rf_hot(); if (hot != "-") rf_print()
      if (hot == "-") printf "hot/v1\n%s\n%s\n|%s\n", RF_HS, RF_HG, RF_HK
      else if (hot != "") { printf "%s\n%s\n%s\n|%s\nhot/v1\n", ENVIRON["READER_HOT_KEY"], RF_HS, RF_HG, RF_HK > hot; close(hot) }
    }'
}

# reader_overlay <pending lines> <index file> <key> -> the standing facts on stdin with the pending lines folded in after
# them, as `reader_facts <file>` gives them over both; the index written as it writes it. Each standing fact stands alone
# under its identity, and a line changes only facts of its own event (a cancel, of the event it names), so only those
# are folded again and the rest keep their place as read. Step, abandon and approval are folded always: the index is theirs.
reader_overlay() {
  [ -z "${BIONIC_COUNT:-}" ] || printf 'overlay reader_overlay\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  READER_HOT_KEY="$3" READER_PENDING="$1" LC_ALL=C awk -F'|' -v ids="$READER_IDENTITY" -v hot="$2" "$_READER_FACTS_AWK"'
    BEGIN { rf_ids(ids); np = split(ENVIRON["READER_PENDING"], PL, "\n"); for (i = 1; i <= np; i++) { n = split(PL[i], G, "|"); t = ""; of = ""
        for (j = 2; j <= n; j++) if (index(G[j], "ev=") == 1) t = substr(G[j], 4); else if (index(G[j], "of=") == 1) of = substr(G[j], 4)
        if (t == "cancel") t = of; if (t != "") TOUCH[t] = 1 }
      TOUCH["step"] = TOUCH["abandon"] = TOUCH["approval"] = 1 }
    $1 == "run/v1" && index($2, "ev=") == 1 && !(substr($2, 4) in TOUCH) { KEPT[++seq] = $0; next }
    { rf($0) }
    END { for (i = 1; i <= np; i++) rf(PL[i]); rf_hot()
      for (q = 1; q <= seq; q++) if (q in KEPT) print KEPT[q]; else if (q in ord) print rf_line(ord[q])
      printf "%s\n%s\n%s\n|%s\nhot/v1\n", ENVIRON["READER_HOT_KEY"], RF_HS, RF_HG, RF_HK > hot; close(hot) }'
}

# A command holds only the facts its readers ask for: one stop, room and late-turn count, a run by its log and head, a
# ruling, born or width line that first sets a field; the kept folds read every line.
READER_HOLD_IDS="run=log,head,key,tree,landing,request, stop= room="
_READER_FILL_AWK='
  { RB += length($0) + 1; if (cp != "") print > cp; E = line_kv("ev"); T = line_kv("at"); J = 0 }
  E == "run" { RN++ }
  E == "hand" && line_kv("what") == "turn-end-unjudged" { LN++ }
  E == "run" && (line_kv("log") line_kv("kind") ~ /regression|point/ || line_kv("answers") line_kv("point") != "") { J = 1 }
  E ~ /^(ruling|dispatch|decision|born|unborn|width)$/ { f = E == "ruling" ? "id" : E == "decision" ? "entry" : E == "width" ? "key" : "row"
    X = E SUBSEP f "=" line_kv(f); J = !(X in OS); if (J) { OS[X] = 1; OV[X, "of"] = E; OV[X, f] = line_kv(f) }
    if (E !~ /^(dispatch|decision|unborn)$/) for (i = 3; i <= NF; i++) if (OV[X, g = substr($i, 1, index($i, "=") - 1)] == "") {
      OV[X, g] = substr($i, length(g) + 2); J = J || g ~ /^(recorded|pushed|shown)$/ } }
  E == "run" && !J { V = line_kv("log"); sub(/.*\//, "", V); sub(/[.]log$/, "", V); sub(/-[0-9]+$/, "", V); B = (V in RF_RUN) ? RF_RUN[V] : ""
    s = ""; n = split("log head key tree landing request", F, " "); for (i = 1; i <= n; i++) if ((v = line_kv(F[i])) != "") s = s "|" F[i] "=" v; RF_RUN[V] = s }
  $1 == "run/v1" && E == "approval" && (V = line_kv("key")) !~ /^standing[.]/ && V != "" && !index("," AP ",", "," V ",") { AP = AP (AP == "" ? "" : ",") V }
  $1 == "run/v1" && E == "cancel" && line_kv("of") == "approval" { s = "," AP ","; V = line_kv("key")
    if (i = index(s, "," V ",")) s = substr(s, 1, i) substr(s, i + length(V) + 2); AP = substr(s, 2, length(s) - 2) }
  E == "run" { rf("run/v1|ev=run|n=" RN "|at=" T) }
  E == "hand" && line_kv("what") == "turn-end-unjudged" { rf("run/v1|ev=hand|what=turn-end-unjudged|n=" LN "|at=" T); next }
  E == "run" && !J { if (B != "") rf("run/v1|ev=cancel|of=run" B); rf($0); next }
  J || E !~ /^(born|ruling|run|carry)$/ { rf($0) }
  END { if (cp != "") close(cp); rf_hot(); s = AP; gsub(",", "|", s)
    printf "%d\n%s\n%s\n|%s\n|%s\n", RB, RF_HS, RF_HG, (s == "" ? "" : s "|"), RF_HK; rf_print(ff); if (ff != "") close(ff) }'
# reader_fill <plan> [<copy>] [<facts file>] -> one read and one fold of the log: bytes, step, abandoned, the state's and the
# facts' approvals, then the facts (or into <facts file>); the lines into <copy>. 2 failed.
reader_fill() (
  set -o pipefail
  reader_events "$1" | LC_ALL=C awk -F'|' -v ids="$READER_IDENTITY $READER_HOLD_IDS" -v cp="${2:-}" -v ff="${3:-}" \
    "$_LINE_FIELDS_AWK$_READER_FACTS_AWK"'BEGIN { rf_ids(ids) }'"$_READER_FILL_AWK"
)

# reader_kept <plan, run log or -> <state|lists|both|answers> [<kind>…] -> the stored state's, lists' or answers' records,
# folded from the log's lines; `both` puts a `lists/v1` line between. 2 unread
reader_kept() {
  local src="${1:-}" part="${2:-}" t IFS=$' \t\n'
  case "$part" in state|lists|both|answers) ;; *) printf 'reader: kept takes state, lists, both or answers\n' >&2; return 2 ;; esac
  shift 2
  t="$(set -o pipefail; _reader_kept_text "$src" "$part" && printf x)" || return 2
  t="${t%x}"; [ -n "$t" ] || return 0
  printf '%s' "$t" | _reader_kept_pick "$part" "$@"
}
# _reader_kept_pick <part> [<kind>…] -> the records of that part, and of those kinds, of the fold's output on stdin
_reader_kept_pick() {
  local part="$1"; shift
  LC_ALL=C awk -F'|' -v part="$part" -v kinds=" $* " '
    $1 ~ /^(state|lists)\/v1$/ { if ($1 == "lists/v1") { pl = 1; if (part == "both") print }; next }
    !pl && $1 == "edge" { next }
    substr($0, 1, 2) == "  " { if (keep) print; next }
    { keep = (part == "both" || (part == "lists") == pl || part == "answers") && (kinds == "  " || index(kinds, " " $1 " ")) }
    keep'
}
# reader_kept_read <plan, run log or -> <part> [awk options] <program> -> it over those records, `_pl` 1 on a list item
reader_kept_read() {
  local IFS=$' \t\n' src="$1" part="$2" t; shift 2
  t="$(set -o pipefail; reader_kept "$src" "$part" && printf x)" || return 2
  t="${t%x}"
  printf '%s' "$t" | awk -F'|' "${@:1:$#-1}" "$_LINE_FIELDS_AWK"'$1 == "lists/v1" { _pl = 1; next } '"${!#}"
}
# reader_filter <plan or run log> <event,…> <state|lists|both> [awk options] <program> -> it over the records the kept fold
# makes of only those events' lines, read at each ask (the hold's copy in a held command) and kept nowhere: a question
# pays for its own kinds of line, not the whole log's. The events must be every kind its records are made from, so the
# whole fold a held report has made already answers alike and is read instead. 2 unread
reader_filter() {
  local IFS=$' \t\n' src="$1" ev="$2" part="$3" plan t; shift 3
  case "$part" in state|lists|both) ;; *) printf 'reader: filter takes state, lists or both\n' >&2; return 2 ;; esac
  case "$ev" in ''|*[!a-z_,-]*) printf 'reader: filter takes events as a comma list\n' >&2; return 2 ;; esac
  plan="$(_reader_plan_of "$src")" || return 2
  [ -f "$plan" ] || return 0
  if declare -F _proof_kept_had >/dev/null 2>&1 && t="$(_proof_kept_had "$plan")"; then
    [ -z "${BIONIC_COUNT:-}" ] || printf 'filter kept\n' 2>/dev/null >>"$BIONIC_COUNT" || :
    t="$(printf '%s' "$t" | _reader_kept_pick "$part"; printf x)"
  else
    [ -z "${BIONIC_COUNT:-}" ] || printf 'filter lines\n' 2>/dev/null >>"$BIONIC_COUNT" || :
    t="$(set -o pipefail; _reader_lines_of "$plan" | { LC_ALL=C grep -E "^run/v1[|]ev=(${ev//,/|})[|]" || [ $? = 1 ]; } \
      | _reader_kept_fold state | _reader_kept_pick "$part" && printf x)" || return 2
  fi
  t="${t%x}"
  printf '%s' "$t" | awk -F'|' "${@:1:$#-1}" "$_LINE_FIELDS_AWK"'$1 == "lists/v1" { _pl = 1; next } '"${!#}"
}
# _reader_kept_text <plan, run log or -> <part> -> the fold's output, kept by lib/proof.sh `_proof_kept` when it is loaded;
# - folds the lines on stdin, for a caller holding a cut of the log
_reader_kept_text() {
  local plan
  [ "$1" != - ] || { _reader_kept_fold "$2"; return; }
  plan="$(_reader_plan_of "$1")" || return 2
  [ -f "$plan" ] || return 0
  if declare -F _proof_kept >/dev/null 2>&1; then _proof_kept "$plan" "$2"; return; fi
  ( set -o pipefail; reader_events "$plan" | _reader_kept_fold "$2" )
}
# _reader_lines_of <plan> -> the run's lines: the hold's copy (lib/proof.sh `_proof_lines`), else the log
_reader_lines_of() {
  if declare -F _proof_lines >/dev/null 2>&1; then _proof_lines "$1"; return; fi
  reader_events "$1"
}
# _reader_plan_of <plan or run log> -> the plan (lib/log.sh `_log_plan`); 2 for a log it joins to none, which is unread,
# not a run with no lines
_reader_plan_of() {
  case "$1" in *.md) printf '%s\n' "$1"; return 0 ;; esac
  bionic_need log.sh _log_plan && bionic_need seal.sh _seal_canon && _log_plan "$(_seal_canon "$1")" || return 2
  printf '%s\n' "$_LOG_PLAN"
}
# _reader_kept_fold <part> -> lib/present.sh's fold over the lines on stdin
_reader_kept_fold() {
  bionic_need present.sh present_at && bionic_need time.sh iso_epoch || return 2
  case "$1" in
    answers) { printf '\035\n'; cat; } | LC_ALL=C awk -F'|' -v w= -v sk=0 \
      "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_READER_FACTS_AWK$_PRESENT_MF_AWK$_PRESENT_ANSWER_AWK" ;;
    *) { printf '\035\n'; cat; } | LC_ALL=C awk -F'|' -v at=0 -v pof=0 -v sof=0 -v sln=0 -v so=/dev/fd/1 -v lo=/dev/fd/1 \
      -v plugin=- -v fold=- "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_READER_FACTS_AWK$_PRESENT_MF_AWK$_PRESENT_STATE_AWK" ;;
  esac
}

# Split on blanks whatever IFS the caller holds.
reader_list() {  # -> `<name> <form>` per question
  local e IFS=$' \t\n'
  for e in $READER_QUESTIONS; do
    e="${e%:*}"; printf '%s %s\n' "${e%%:*}" "${e#*:}"
  done
}

reader_main() {  # <plan> <question> [args] -> the answer; 2 refused; a failed fold is the exit
  local plan="${1:-}" q="${2:-}" e form fn rc pf=on IFS=$' \t\n'
  for e in $READER_QUESTIONS; do
    [ "${e%%:*}" = "$q" ] || continue
    fn="${e##*:}"; form="${e#*:}"; form="${form%%:*}"
    if [ ! -f "$plan" ] || ! reader_log "$plan" >/dev/null; then
      printf 'reader: %s is not a plan in plans/ or incidents/, or one folder below\n' "$plan" >&2; return 2
    fi
    shift 2
    [ "$form" != raw ] || { "$fn" "$plan" "$@"; return; }
    # Under pipefail, a failed fold is the exit.
    shopt -qo pipefail || pf=off
    set -o pipefail
    if _reader_at "$plan" 2>/dev/null; then
      if [ "$form" = yes ]; then _reader_answer "$fn" "$plan" "$@" >/dev/null; else _reader_answer "$fn" "$plan" "$@"; fi
    else line_untold >&2; fi
    rc=$?
    [ "$pf" = on ] || set +o pipefail
    return "$rc"
  done
  printf 'reader: no question %s. usage: reader <plan> <question> [args]; the questions:\n' "'$q'" >&2
  reader_list >&2
  return 2
}

# _reader_at <plan> -> 0 with the facts ready: _READER_AT_FILE in a hold, else _PROOF_FACTS, and _PROOF_RF_IX; 1 unread
_READER_AT_FILE=""
_reader_at() {
  _READER_AT_FILE=""
  bionic_need proof.sh _proof_facts_hold || return 1
  if _proof_held_dir; then _proof_facts_hold "$1" && [ -n "$_PROOF_FACTS_KEY" ] || return 1; _READER_AT_FILE="$_PROOF_HELD_FOLD"; return 0; fi
  _proof_present "$1" && [ -n "$_PROOF_FACTS_KEY" ]
}
_reader_answer() {  # <function> <plan> [args] -> its answer over those facts
  case "$1" in
    reader_q_step) _reader_hot_take "$_PROOF_RF_IX"; reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
    reader_q_approved) _reader_hot_take "$_PROOF_RF_IX"; reader_v_approved "$2" "${3:-}"; return ;;
  esac
  ( reader_facts() { if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PROOF_RF_IX"; elif [ -n "$_READER_AT_FILE" ]; then cat "$_READER_AT_FILE"
      else printf '%s' "$_PROOF_FACTS"; fi; }
    "$@" )
}

_reader_needs() {  # <question> <usage> <value> -> 0 given, else 2 with the usage
  [ -n "$3" ] && return 0
  printf 'reader: usage: reader <plan> %s %s\n' "$1" "$2" >&2; return 2
}

# The folds over many events, each a question in the stored records' shape.
reader_question kept list reader_q_kept
reader_q_kept() { _reader_needs kept '<state|lists|both|answers> [kind…]' "${2:-}" || return 2; reader_kept "$@"; }
reader_question rounds list reader_q_rounds
reader_q_rounds() { reader_ask_rounds "$1"; }
reader_question run list reader_q_run
reader_q_run() { reader_kept "$1" state run approval; }
reader_question rows list reader_q_rows
reader_q_rows() { reader_kept "$1" state row task; }
reader_question asked list reader_q_asked
reader_q_asked() { reader_kept "$1" both asked round; }
reader_question debt list reader_q_debt
reader_q_debt() { reader_kept "$1" state debt; }
reader_question instructs list reader_q_instructs
reader_q_instructs() { reader_kept "$1" state instruct; }
reader_question landings list reader_q_landings
reader_q_landings() { reader_kept "$1" both count landing; }
reader_question settled list reader_q_settled
reader_q_settled() { reader_kept "$1" both task finding; }
reader_question review-proofs list reader_q_review_proofs
reader_q_review_proofs() { reader_kept "$1" state proof; }
reader_question greens list reader_q_greens
reader_q_greens() { reader_kept "$1" state gr regress; }
reader_question standings list reader_q_standings
reader_q_standings() { reader_kept "$1" state standing; }
reader_question rules list reader_q_rules
reader_q_rules() { reader_kept "$1" state rule; }
reader_question sums list reader_q_sums
reader_q_sums() { reader_kept "$1" state sum; }

# A step's own fields; lib/proof.sh `proof_step_event` refuses others.
READER_STEP_FIELDS="8:cleanup,tmp-wiped,tasks-completed 9:delivered,archived,deployed,verified,monitored"
reader_step_fields() {  # <step> -> the fields its event may carry
  local e IFS=$' \t\n'
  for e in $READER_STEP_FIELDS; do [ "${e%%:*}" = "${1%[ab]}" ] && printf '%s\n' "${e#*:}" | tr ',' ' '; done
  return 0
}

# reader_fold_load: a ready facts file is read into READER_FOLD once a path and key, the step and approvals from its
# index. With no key it is read each load.
READER_FOLD=""; READER_FOLD_SRC=""; READER_FOLD_HOT=""; READER_STEP=""; _READER_HOT_STEP=""; _READER_HOT_GONE=""; _READER_HOT_KEYS="|"
reader_fold_load() {  # <facts file or empty> <key> -> 0 with READER_FOLD; 1 unreadable
  if [ -z "$2" ] || [ "$READER_FOLD_SRC" != "$1 $2" ]; then
    READER_FOLD=""; READER_FOLD_SRC=""; READER_FOLD_HOT=""
    if [ -n "$1" ]; then
      # The shell's `read` takes a file a byte at a time.
      [ -r "$1" ] || return 1; READER_FOLD="$(<"$1")"; [ -z "$READER_FOLD" ] || READER_FOLD="$READER_FOLD"$'\n'
      [ -z "${BIONIC_COUNT:-}" ] || ! bionic_need log.sh _log_bytes || { _log_bytes "$READER_FOLD"; printf 'bytes reader_fold_load %s\n' "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
    fi
    if [ -n "$1" ] && _reader_hot_index "$1" "$2"; then READER_FOLD_HOT="$_READER_HOT_IX"
    else _reader_hot_walk "$READER_FOLD"; READER_FOLD_HOT="$_READER_HOT_STEP"$'\n'"$_READER_HOT_GONE"$'\n'"$_READER_HOT_KEYS"; fi
    [ -z "$2" ] || READER_FOLD_SRC="$1 $2"
  fi
  _reader_hot_take "$READER_FOLD_HOT"
}
# _reader_hot <facts or `-` index> -> _READER_HOT_STEP, _READER_HOT_GONE, _READER_HOT_KEYS, from an index when the
# text is the indexed facts, else walked.
READER_HELD_FILE=""; READER_HELD_KEY=""
_reader_hot() {
  local c
  [ -n "$1" ] || { _reader_hot_take ""; return 0; }
  case "$1" in "hot/v1"$'\n'*) _reader_hot_take "${1#hot/v1$'\n'}"; return 0 ;; esac
  if [ -n "$READER_FOLD_HOT" ] && [ "$1"$'\n' = "$READER_FOLD" ]; then _reader_hot_take "$READER_FOLD_HOT"; return 0; fi
  if [ -n "$READER_HELD_KEY" ] && [ -f "$READER_HELD_FILE" ] && c="$(<"$READER_HELD_FILE")" && [ "$1" = "$c" ] \
     && _reader_hot_index "$READER_HELD_FILE" "$READER_HELD_KEY"; then
    _reader_hot_take "$_READER_HOT_IX"; return 0
  fi
  _reader_hot_walk "$1"
}
# _reader_hot_index <facts file> <key> -> 0 with _READER_HOT_IX from `<file>.hot` when whole and led by <key>, else 1.
_READER_HOT_IX=""
_reader_hot_index() {
  local h
  _READER_HOT_IX=""
  [ -n "$2" ] && [ -f "$1.hot" ] && h="$(<"$1.hot")" || return 1
  case "$h" in "$2"$'\n'*$'\n'hot/v1) ;; *) return 1 ;; esac
  h="${h%$'\n'hot/v1}"; _READER_HOT_IX="${h#*$'\n'}"
}
_reader_hot_take() {  # <index: step, abandoned, keys, a line each>
  local h="$1"
  _READER_HOT_STEP="${h%%$'\n'*}"; h="${h#*$'\n'}"
  _READER_HOT_GONE="${h%%$'\n'*}"; h="${h#*$'\n'}"
  _READER_HOT_KEYS="${h%%$'\n'*}"; _READER_HOT_KEYS="${_READER_HOT_KEYS:-|}"
}
_reader_hot_walk() {  # <facts> -> the three `_reader_hot` sets, walked in the shell
  local l k nf=1 IFS=$'\n'
  local -a ls
  _READER_HOT_STEP=""; _READER_HOT_GONE=""; _READER_HOT_KEYS="|"
  [ -n "$1" ] || return 0
  case "$-" in *f*) nf="" ;; esac
  set -f; ls=($1); [ -z "$nf" ] || set +f
  for l in "${ls[@]}"; do
    case "$l" in
      "run/v1|ev=step|"*) _READER_HOT_STEP="$l" ;;
      "run/v1|ev=abandon|"*) _READER_HOT_GONE=1 ;;
      "run/v1|ev=approval|"*) line_field_v k "$l" key && _READER_HOT_KEYS="$_READER_HOT_KEYS$k|" ;;
    esac
  done
}

reader_question log raw reader_q_log
# reader_q_log <plan> [--tail <n>] [--ev <kind>[,<kind>…]] [--line <n>[-<m>]] -> the log's lines verbatim; 2 no log
reader_q_log() {
  local log t="" ev="" a=1 b=0
  log="$(reader_log "$1")" || return 2; shift
  while [ "$#" -gt 0 ]; do
    case "$1:${2:-}" in
      --tail:[1-9]*) t="$2" ;; --ev:[a-z]*) ev="$2" ;; --line:[1-9]*) a="${2%%-*}" b="${2#*-}" ;; *) a=x ;;
    esac
    case "$t:$a:$b" in *[!0-9:]*|*::*|*:) a=x ;; esac
    case "$a:$ev" in *[!0-9a-z,:]*|x*) printf 'reader: log takes --tail <n>, --ev <kind>[,<kind>…] or --line <n>[-<m>]\n' >&2; return 2 ;; esac
    shift 2
  done
  bionic_need log.sh log_file && log_file "$log" || return 2
  reader_lines "$log" reader_q_log | LC_ALL=C awk -F'|' -v a="$a" -v b="$b" -v kinds=",$ev," -v t="$t" "$_READER_AWK"'
    NR < a + 0 || (b + 0 && NR > b + 0) || (kinds != ",," && !index(kinds, "," ev() ",")) { next }
    t == "" { print; next }
    { r[++k] = $0 } END { for (i = (k > t ? k - t + 1 : 1); i <= k; i++) print r[i] }'
}

reader_question step value reader_q_step
reader_q_step() {  # <plan> -> n=<step>, its own fields, state=open|delivered|abandoned|unlogged
  local t READER_STEP _READER_HOT_STEP _READER_HOT_GONE _READER_HOT_KEYS
  t="$(reader_facts "$1" -)" || return
  _reader_hot "$t"; reader_v_step "$1"; printf '%s\n' "$READER_STEP"
}
reader_v_step() {  # <plan> -> READER_STEP from the facts noted last
  # Step 9 is delivered unless `delivered=no`; a page at 15 no step has moved stands at 0.
  local l="$_READER_HOT_STEP" n="" d="" f="" e w v IFS=$' \t\n'
  if [ -n "$l" ]; then
    line_field_v n "$l" n; line_field_v d "$l" delivered
    for e in $READER_STEP_FIELDS; do
      [ "${e%%:*}" = "${n%[ab]}" ] || continue
      w="${e#*:},"
      while [ -n "$w" ]; do line_field_v v "$l" "${w%%,*}" && [ -n "$v" ] && f="$f${w%%,*}=$v"$'\n'; w="${w#*,}"; done
    done
  fi
  [ -n "$n" ] || [ -n "$_READER_HOT_GONE" ] || [ "$(plan_read_header "$1" canonical_sdlc_version 2>/dev/null)" != canonical_sdlc_version=15 ] || n=0
  [ "$n" != 0 ] || [ -n "$l" ] || ! _reader_lost "$1" || { READER_STEP=state=unlogged; return 0; }
  if [ -n "$_READER_HOT_GONE" ]; then e=abandoned; elif [ "$n" = 9 ] && [ "$d" != no ]; then e=delivered; else e=open; fi
  READER_STEP="${n:+n=$n$'\n'}${f}state=$e"
}

reader_question approved yes reader_q_approved
reader_q_approved() {  # <plan> <key> -> 0 when an approval of <key> stands
  _reader_needs approved '<key>' "${2:-}" || return 2
  local t _READER_HOT_STEP _READER_HOT_GONE _READER_HOT_KEYS
  t="$(reader_facts "$1" -)" || return
  _reader_hot "$t"; reader_v_approved "$@"
}
reader_v_approved() {  # <plan> <key> -> the same, from the facts noted last
  _reader_needs approved '<key>' "${2:-}" || return 2
  case "$_READER_HOT_KEYS" in *"|$2|"*) return 0 ;; esac
  return 1
}

reader_question proof list reader_q_proof
reader_q_proof() {  # <plan> <head> [kind] -> the proofs at <head>
  _reader_needs proof '<head> [kind]' "${2:-}" || return 2
  reader_facts "$1" | awk -F'|' -v h="$2" -v k="${3:-}" "$_READER_AWK"'
    ev() == "proof" && line_kv("head") == h && (k == "" || line_kv("kind") == k)'
}

reader_question green yes reader_q_green
reader_q_green() {  # <plan> <head> -> 0 when the whole run at <head> stands at rc=0
  _reader_needs green '<head>' "${2:-}" || return 2
  reader_facts "$1" | awk -F'|' -v h="$2" "$_READER_AWK"'
    ev() == "proof" && line_kv("kind") == "regression" && line_kv("head") == h && line_kv("rc") == "0" { f = 1 }
    END { exit !f }'
}

reader_question head-proof list reader_q_head_proof
reader_q_head_proof() {  # <plan> [head] -> lib/proof.sh `proof_head` at <head>, the working head when none; 1 not proved
  local tree
  bionic_need proof.sh proof_head || return 2
  tree="$(git -C "$(dirname "$1")" rev-parse --show-toplevel 2>/dev/null)" && [ -n "$tree" ] \
    || { printf 'reader: %s lies in no git tree, so no head of it can be proved\n' "$1" >&2; return 2; }
  proof_head "$1" "$tree" "${2:-}"
}

reader_question landed list reader_q_landed
reader_q_landed() {  # <plan> [row] -> each landing
  reader_facts "$1" | awk -F'|' -v r="${2:-}" "$_READER_AWK"'
    ev() == "published" && (r == "" || line_kv("row") == r)'
}

# approve:D<n> reads as decide:D<n>; lib/owed.sh `owed_key` reads it here too.
_READER_KEY_AWK='
function ask_key(k) { return k ~ /^approve:D[0-9]+$/ ? "decide:" substr(k, 9) : k }
'
# An ask's round, by key and round (absent, 1).
_READER_ASK_AWK="$_READER_KEY_AWK"'
function ask_round(   r) { r = line_kv("round"); return ask_key(line_kv("key")) SUBSEP (r == "" ? 1 : r) }
function ask_line(k, r, st, se, op, ti, pr, by, cl, rd, ad, ev) {
  if (st == "open") printf "run/v1|ev=ask|key=%s|state=open|sent=%s|at=%s|title=%s|prompt=%s", k, se, op, ti, pr
  else printf "run/v1|ev=ask|key=%s|state=closed|by=%s|at=%s|opened=%s|sent=%s", k, by, cl, op, se
  printf "|round=%s%s\n", r, (rd != "" ? "|answer=" rd "|answered=" ad "|event=" ev : "") }
'

reader_question asks list reader_q_asks
reader_q_asks() {  # <plan> -> each ask whose round is open
  # A round is open by `reader_ask_rounds`; its reply closes it, an approval does not.
  { reader_ask_rounds "$1"; printf '\034\n'; reader_facts "$1"; } | awk -F'|' "$_READER_AWK$_READER_ASK_AWK"'
    $0 == "\034" { facts = 1; next }
    !facts { if (line_kv("state") == "open") round_open[ask_round()] = 1; next }
    ev() == "ask" {
      id = line_kv("key") SUBSEP line_kv("round")
      if (!(ask_round() in round_open)) { delete open[id]; next }
      if (!(id in seen)) { seen[id] = 1; ord[++n] = id }
      open[id] = $0
    }
    END { for (i = 1; i <= n; i++) if (ord[i] in open) print open[ord[i]] }'
}

# reader_ask_rounds <plan|-> -> each ask round (key, round) as one line, open until its reply. `-` reads stdin.
reader_ask_rounds() (  # <plan|-> -> one line per round; 2 unreadable
  set -o pipefail
  { if [ "${1:-}" = - ]; then cat; else _reader_lines_of "$1"; fi; } \
  | awk -F'|' "$_READER_AWK$_READER_ASK_AWK"'
    ev() == "ask" { i = ask_round(); a = line_kv("at")
      if (!(i in ST)) { ord[++m] = i; ST[i] = "open"; SE[i] = "-" }
      # opened is the first act that is no close
      if (!(i in OS) && line_kv("reply") == "") { OS[i] = 1; OP[i] = a }
      if ((v = line_kv("sent")) != "") SE[i] = v
      if ((v = line_kv("title")) != "") TI[i] = v
      if ((v = line_kv("prompt")) != "") PR[i] = v
      if ((v = line_kv("answer")) != "") { RD[i] = v; AD[i] = a; EV[i] = line_kv("event") }
      if ((v = line_kv("reply")) != "") { ST[i] = "closed"; BY[i] = v; CL[i] = a } }
    END { for (j = 1; j <= m; j++) { i = ord[j]; split(i, p, SUBSEP); ask_line(p[1], p[2], ST[i], SE[i], OP[i], TI[i], PR[i], BY[i], CL[i], RD[i], AD[i], EV[i]) } }'
)

# holds, stop, status and ready also read the Tasks table through lib/plan-read.sh.
reader_identity finding ref
reader_identity debt concept kind
reader_identity admitted id
reader_identity dispatch row name
reader_identity verdict row commit suite
# One order, one handoff, one drop and one tree per row stand at a time.
reader_identity order
reader_identity handoff
reader_identity drop row
reader_identity tree row

# `dropped(<row>)`: a drop stands and the row has not landed. The questions and the fill put it before their program.
_READER_DROP_AWK='
ev() == "drop" { _dropped[line_kv("row")] = 1 }
ev() == "published" { _landed[line_kv("row")] = 1 }
function dropped(r) { return (r in _dropped) && !(r in _landed) }
'

# The row fold: per row `_row_state` (latest of dispatched, candidate, ready, returned, stalled, landed), `_row_held`,
# `_row_name`, `_row_dispatch`, `_row_commit`, `_row_tree`, `_row_tree_nr`, `_row_tree_held` (the last timed), `_row_until`.
_READER_ROW_AWK='
{ _r = line_kv("row"); _e = (_r == "") ? "" : ev() }
_r != "" && !(_r in _row_seen) { _row_seen[_r] = 1; _row_order[++_rows] = _r }
_e == "dispatch" { _row_dispatch[_r] = $0 }
# an untimed dispatch sets the state only while no other fact of the row stands
_e == "dispatch" && line_kv("at") == "" { if (!(_r in _row_state)) _row_state[_r] = "dispatched"; _e = "" }
_e == "dispatch" { _row_state[_r] = "dispatched"; _row_held[_r] = "active"; _row_name[_r] = line_kv("name"); delete _row_until[_r] }
_e == "held" { _row_until[_r] = line_kv("until") }
_e == "published" { _row_state[_r] = _row_held[_r] = "landed"; _row_commit[_r] = line_kv("commit") }
_e == "candidate" || _e == "ready" || _e == "returned" || _e == "stalled" { _row_state[_r] = _e }
# an untimed tree holds none for the scheduler
_e == "tree" { _row_tree[_r] = $0; _row_tree_nr[_r] = NR; if (line_kv("at") != "") _row_tree_held[_r] = $0 }
'

# The one asker of a row's tree outside the reader.
reader_trees() {  # <plan> -> each row's latest tree fact, fact order; 2 unreadable
  local f
  f="$(reader_facts "$1")" || return 2
  printf '%s\n' "$f" | awk -F'|' "$_READER_AWK$_READER_ROW_AWK"'
    END { for (r in _row_tree) at[_row_tree_nr[r]] = r; for (i = 1; i <= NR; i++) if (i in at) print _row_tree[at[i]] }'
}

_reader_of() {  # <plan> <type> [<field> <value>] -> its standing facts
  reader_facts "$1" | awk -F'|' -v t="$2" -v k="${3:-}" -v v="${4:-}" "$_READER_AWK"'
    ev() == t && (v == "" || line_kv(k) == v)'
}

_reader_last() {  # <plan> <type> -> the latest fact's fields as key=value, `ev=` dropped
  reader_facts "$1" | awk -F'|' -v t="$2" "$_READER_AWK"'
    ev() == t { l = $0 }
    END { n = split(l, p, "|"); for (i = 2; i <= n; i++) if (index(p[i], "ev=") != 1) print p[i] }'
}

reader_question holds list reader_q_holds
reader_q_holds() {  # <plan> -> each open ask that holds something, with `holds=`
  # An ask holds its `holds=`, a step approval the next step, an approval each row waiting on it, a waiver, finding or
  # hold the integrate rows; never a landed or dropped row.
  { plan_read_waits "$1" 2>/dev/null; printf '\034\n'; reader_facts "$1" | awk -F'|' "$_READER_AWK"'ev() == "published" || ev() == "drop"'
    printf '\035\n'; reader_q_asks "$1"; } \
  | awk -F'|' "$_READER_AWK$_READER_DROP_AWK"'
    function rows(k,   a, i, r, o) {
      if (k ~ /^(approve|decide):/) a = "approval:" substr(k, index(k, ":") + 1); else if (k !~ /^(waive|finding|row|hold):/) return ""
      for (i = 1; i <= n; i++) { r = ord[i]; if (!(r in landed) && !dropped(r) && (a == "" ? knd[r] == "integrate" : ((r, a) in waits))) o = o (o == "" ? "" : ", ") r }
      return o
    }
    $0 == "\034" || $0 == "\035" { part++; next }
    !part { split($0, w, "\t"); if (w[2] == "kind") { ord[++n] = w[1]; knd[w[1]] = w[3] } else if (w[2] == "wait") waits[w[1], w[3]] = 1; next }
    part == 1 { if (ev() == "published") landed[line_kv("row")] = 1; next }
    line_kv("holds") != "" { print; next }
    { k = line_kv("key"); h = (k ~ /^approve:step[0-9]+$/) ? "step " (substr(k, 13) + 1) : rows(k) }
    h != "" {
      h = "holds=" h; m = split($0, p, "|"); o = p[1]; put = 0
      for (i = 2; i <= m; i++) { f = substr(p[i], 1, index(p[i], "=") - 1)
        if (!put && (f == "at" || f > "holds")) { o = o "|" h; put = 1 }
        o = o "|" p[i] }
      print o
    }'
}

reader_question reviews list reader_q_reviews
reader_q_reviews() {  # <plan> [head] -> review proofs and question waivers
  reader_facts "$1" | awk -F'|' -v h="${2:-}" "$_READER_AWK"'
    (ev() == "proof" && line_kv("kind") == "review" || ev() == "waiver" && line_kv("question") != "") && (h == "" || line_kv("head") == h)'
}

reader_question ledger list reader_q_ledger
reader_q_ledger() {  # <plan> [d] -> each decision round, of <d> when named
  _reader_of "$1" decision d "${2:-}"
}

reader_question findings list reader_q_findings
reader_q_findings() {  # <plan> [to] -> each finding, of those moved to <to>
  _reader_of "$1" finding to "${2:-}"
}

reader_question debts list reader_q_debts
reader_q_debts() {  # <plan> [all] -> each open debt, admitted red no void names and carried finding; all: every debt
  [ "${2:-}" != all ] || { _reader_of "$1" debt; return; }
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'
    { e = ev(); id = line_kv("id") }
    e == "debt" && line_kv("burned") == "" || e == "finding" && line_kv("to") == "carried" { o[++n] = $0 }
    e == "admitted" { o[++n] = $0; a[id] = n }
    e == "void" && (id in a) { delete o[a[id]] }
    END { for (i = 1; i <= n; i++) if (i in o) print o[i] }'
}

reader_question stop value reader_q_stop
reader_q_stop() {  # <plan> -> the last stop's fields, then order=, asks=<open count>, ready=<rows ready now>
  # The ready rows are ready now; the stop line `ready=` was ready then.
  _reader_last "$1" stop | grep -v '^ready='
  reader_q_order "$1" | grep '^order='
  printf 'asks=%s\n' "$(reader_q_asks "$1" | grep -c .)"
  printf 'ready=%s\n' "$(_reader_ready_rows "$1" | tr '\n' ' ' | sed 's/ $//')"
}

reader_question order value reader_q_order
reader_q_order() {  # <plan> -> order=given with said= and at=, else order=none
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'
    ev() == "order" { a = line_kv("act"); s = line_kv("said"); t = line_kv("at") }
    END { if (a == "given") { print "order=given"; print "said=" s; print "at=" t } else print "order=none" }'
}

reader_question instructions list reader_q_instructions
reader_q_instructions() {  # <plan> [undisposed|all] -> the standing ones (undisposed: with no home); all: every event
  reader_facts "$1" | awk -F'|' -v m="${2:-}" "$_READER_AWK"'
    ev() != "instruct" { next }
    m == "all" { print; next }
    { i = line_kv("id"); a = line_kv("act") }
    a == "given" { if (!(i in g)) o[++n] = i; g[i] = $0 }
    a == "lifted" { delete g[i] }
    a == "disposed" { d[i] = 1 }
    END { for (k = 1; k <= n; k++) if ((o[k] in g) && !(m == "undisposed" && (o[k] in d))) print g[o[k]] }'
}
reader_instruct_lines() {  # <plan> -> `instruction: I<n> — <words>` each, as the push and resume print it
  reader_q_instructions "$1" | awk -F'|' "$_READER_AWK"'{ print "instruction: " line_kv("id") " — " line_kv("said") }'
}

reader_question hands list reader_q_hands
reader_q_hands() {  # <plan> -> each hand event and hand landing
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'
    ev() == "hand" || ev() == "published" && line_kv("kind") == "hand"'
}

# One status function for both questions; dropped wins.
_READER_STATUS_AWK='
function row_status(r,   s, n, p, i) {
  s = dropped(r) ? "dropped" : _row_state[r]
  print "state=" (s == "" ? "pending" : s)
  n = split(_row_dispatch[r], p, "|"); for (i = 2; i <= n; i++) if (p[i] !~ /^(ev|row|at)=/) print p[i]
  $0 = _row_tree[r]; if (line_kv("path") != "") { print "tree=" line_kv("path"); print "branch=" line_kv("branch"); print "base=" line_kv("base") }
  if (_row_commit[r] != "") print "commit=" _row_commit[r]
}
'

reader_question status value reader_q_status
reader_q_status() {  # <plan> <row> -> state=, its dispatch contract, tree and landing commit
  [ -z "${BIONIC_COUNT:-}" ] || printf 'status reader_q_status\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  # A row the Tasks table lacks has no status.
  _reader_needs status '<row>' "${2:-}" || return 2
  plan_read_row "$1" Tasks id "$2" >/dev/null || return 1
  reader_facts "$1" | awk -F'|' -v r="$2" "$_READER_AWK$_READER_DROP_AWK$_READER_ROW_AWK$_READER_STATUS_AWK"'
    END { row_status(r) }'
}

# Every row in one pass; a Tasks row no fact names is pending, for the caller to join.
reader_question statuses value reader_q_statuses
reader_q_statuses() {  # <plan> -> row=<id> then its status lines, per row; 2 unreadable
  [ -z "${BIONIC_COUNT:-}" ] || printf 'status reader_q_statuses\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  local f
  f="$(reader_facts "$1")" || return 2
  [ -n "$f" ] || return 0
  printf '%s\n' "$f" | awk -F'|' "$_READER_AWK$_READER_DROP_AWK$_READER_ROW_AWK$_READER_STATUS_AWK"'
    END { for (i = 1; i <= _rows; i++) { print "row=" _row_order[i]; row_status(_row_order[i]) } }'
}

reader_question ready yes reader_q_ready
reader_q_ready() {  # <plan> <row> [dep…] -> 0 when not landed, not dispatched, every wait met
  # No deps: the plan's waits. Named deps must each land.
  _reader_needs ready '<row> [dep…]' "${2:-}" || return 2
  local plan="$1" row="$2" deps; shift 2
  deps="$*"
  if [ -z "$deps" ]; then
    [ "$(_reader_ready_rows "$plan" "$row")" = "$row" ]; return
  fi
  reader_facts "$plan" | awk -F'|' -v r="$row" -v deps="$deps" "$_READER_AWK$_READER_DROP_AWK"'
    ev() == "dispatch" && line_kv("row") == r { held = 1 }
    END { if ((r in _landed) || held || dropped(r)) exit 1
      n = split(deps, d, " "); for (i = 1; i <= n; i++) if (!(d[i] in _landed) && !dropped(d[i])) exit 1 }'
}

# The run's pull request is the newest `part=pr` published fact; its state is the host's.
reader_question pr value reader_q_pr
reader_q_pr() {  # <plan> -> the newest request's fields, `ev=` and `part=` dropped; 1 none
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'
    is_pr() { l = $0 }
    END { if (l == "") exit 1; n = split(l, p, "|"); for (i = 2; i <= n; i++) if (p[i] !~ /^(ev|part)=/) print p[i] }'
}

# The judge the person named is the approval `key=judge` (`check-from`), the newest standing.
reader_question judge value reader_q_judge
reader_q_judge() {  # <plan> -> the judge's fields, `ev=` and `key=` dropped; 1 none
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'
    ev() == "approval" && line_kv("key") == "judge" { l = $0 }
    END { if (l == "") exit 1; n = split(l, p, "|"); for (i = 2; i <= n; i++) if (p[i] !~ /^(ev|key)=/) print p[i] }'
}

reader_question handoff value reader_q_handoff
reader_q_handoff() {  # <plan> -> path= and at=
  _reader_last "$1" handoff
}

# A session's first bind is its answer (lib/binding.sh `bind_record_session` writes no second).
reader_question sessions list reader_q_sessions
reader_q_sessions() {  # <plan> -> each session once, by its first bind, in order
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'ev() == "bind" && !seen[line_kv("session")]++'
}

reader_question verdicts list reader_q_verdicts
reader_q_verdicts() {  # <plan> [row] -> each verdict standing
  _reader_of "$1" verdict row "${2:-}"
}

# The plan's authored parts, asked of lib/plan-read.sh; a row answers its authored cells alone.
# shellcheck source=/dev/null
. "$_READER_LIB_DIR/plan-read.sh"
bionic_need scale.sh scale_tier_awk

reader_question header value reader_q_header
reader_q_header() {  # <plan> [key] -> key=value per header key; 1 absent
  plan_read_header "$1" "${2:-}"
}

reader_question row value reader_q_row
reader_q_row() {  # <plan> <id> -> the nine authored cells as key=value; 1 no row
  _reader_needs row '<id>' "${2:-}" || return 2
  local cells
  cells="$(plan_read_row "$1" Tasks id "$2")" || return 1
  printf '%s\n' "$cells" | awk -v want="id step kind task deps size serves files artifact" '
    { e = index($0, "="); v[substr($0, 1, e - 1)] = substr($0, e + 1) }
    END { n = split(want, w, " "); for (i = 1; i <= n; i++) print w[i] "=" v[w[i]] }'
}

reader_question criterion value reader_q_criterion
reader_q_criterion() {  # <plan> <id> -> its criteria row as key=value; 1 none
  _reader_needs criterion '<id>' "${2:-}" || return 2
  plan_read_row "$1" "$PLAN_READ_CRITERIA" Criterion "$2"
}

reader_question cell value reader_q_cell
reader_q_cell() {  # <plan> <criterion> -> state= and by=; 1 not in the plan
  _reader_needs cell '<criterion>' "${2:-}" || return 2
  local all
  all="$(reader_cells "$1")" || return
  printf '%s\n' "$all" | awk -F'\037' -v c="$2" '
    $1 == c { print "state=" $2; if ($3 != "") print "by=" $3; f = 1; exit }
    END { exit !f }'
}

# reader_cells <plan> [head] [flag head] -> per criterion, in order:
# `<criterion>\037<state>\037<by>\037<tier>\037<evidence>\037<auditor>\037<confirmed>\037<serves>`. A standing
# approval, waiver or passing proof naming it discharges it; an untimed proof displaces no timed waiver, an approval
# only what nothing else does. auditor: an untimed proof `auditor=`, else its verdict (at <flag head>, CONFIRMED alone),
# else the review, at <head>. 1 for none.
reader_cells() {
  local _rc_plan="$1" _rc_head="${2:-}" _rc_test _rc_facts _rc_flag="${3:-}"
  _rc_test="$(plan_read_rows "$_rc_plan" "$PLAN_READ_CRITERIA" criterion 2>/dev/null)" || _rc_test=""
  [ -n "$_rc_test" ] || return 1
  _rc_facts="$(reader_facts "$_rc_plan")" || return
  printf 'E\n%s\nF\n%s\n' "$_rc_test" "$_rc_facts" | awk -F'|' -v h="$_rc_head" -v fh="$_rc_flag" "$_READER_AWK$(scale_tier_awk)"'
    function cell(s, k,   n, i, c) { n = split(s, c, "\t"); for (i = 1; i <= n; i++) if (index(c[i], k "=") == 1) return substr(c[i], length(k) + 2); return "" }
    $0 == "E" || $0 == "F" { part = $0; next }
    $0 == "" { next }
    part == "E" { c = cell($0, "criterion"); if (c == "" || (c in seen)) next; seen[c] = 1; ord[++n] = c; tier[c] = tier_of(cell($0, "test-type")); req[c] = cell($0, "requirement"); next }
    { e = ev(); c = (e == "approval") ? line_kv("key") : line_kv("ac") }
    e == "proof" && line_kv("kind") == "review" && line_kv("question") == "evidence" && h != "" && line_kv("head") == h { review = (line_kv("result") == "pass") ? "CONFIRMED" : "REFUTED" }
    c == "" || !(c in seen) { next }
    e == "proof" && line_kv("kind") == "verdict" { x = line_kv("head"); v = line_kv("verdict")
      if (h != "" && x == h || fh != "" && x == fh && v == "CONFIRMED") vd[c] = v; next }
    e == "approval" { if (by[c] == "") by[c] = "approval"; g = line_kv("by"); gsub(/[^A-Za-z0-9._-]+/, "-", g); sub(/^-+/, "", g); sub(/-+$/, "", g)
      ok[c] = g " " substr(line_kv("at"), 1, 10) " " (line_kv("said") != "" ? line_kv("said") : c) }
    e == "proof" && line_kv("at") == "" && by[c] == "waiver" && at_[c] != "" { next }
    e == "waiver" || e == "proof" && line_kv("rc") ~ /^0?$/ && line_kv("result") != "fail" {
      by[c] = e; ev_[c] = line_kv("evidence"); aud[c] = line_kv("auditor"); at_[c] = line_kv("at") }
    END {
      for (i = 1; i <= n; i++) {
        c = ord[i]; b = by[c]
        ev1 = (b == "proof" || b == "waiver") ? ev_[c] : ""; a = (b == "proof" && at_[c] == "" && aud[c] != "") ? aud[c] : (c in vd) ? vd[c] : review
        print c "\037" (b == "" ? "pending" : "discharged") "\037" b "\037" tier[c] "\037" ev1 "\037" a "\037" ok[c] "\037" req[c]
      }
    }'
}

# reader_criteria <plan> -> each criterion id, in order, with no fold.
reader_criteria() {  # 1 when the plan names none
  ( reader_facts() { :; }; reader_cells "$1" ) | awk -F'\037' '{ print $1; f = 1 } END { exit !f }'
}

_reader_ready_rows() {  # <plan> [row] -> the rows ready now, or <row> alone; 1 not in the plan
  # A wait is met by: a row landing or dropped, approval:<key> its approval, approval:plan Step 3 at Step 4 on, a
  # proof one not failed, step:<n> the step; nothing else. An integrate row is never ready once the PR is published.
  local waits
  waits="$(plan_read_waits "$1" "${2:-}")" || return 1
  { printf '%s\n\034\n' "$waits"; reader_facts "$1"; } | awk -F'|' "$_READER_AWK$_READER_DROP_AWK"'
    function met(t, v) {
      if (t == "row") return (v in landed) || dropped(v)
      if (v == "approval:plan") return (("step3" in appr) && cur ~ /^[0-9]+$/ && cur + 0 >= 4)
      if (v ~ /^approval:/) return (substr(v, 10) in appr)
      if (v ~ /^proof:/) return (substr(v, 7) in proved)
      if (v ~ /^step:/) return (cur ~ /^[0-9]+$/ && cur + 0 >= substr(v, 6) + 0)
      return 0
    }
    $0 == "\034" { facts = 1; next }
    !facts { split($0, w, "\t"); if (w[2] == "kind") { ord[++n] = w[1]; kd[w[1]] = w[3] } else { nw[w[1]]++; wt[w[1], nw[w[1]]] = w[2]; wv[w[1], nw[w[1]]] = w[3] }; next }
    ev() == "published" { landed[line_kv("row")] = 1 }
    is_pr() { pr = 1 }
    ev() == "dispatch" { held[line_kv("row")] = 1 }
    ev() == "approval" { appr[line_kv("key")] = 1 }
    ev() == "step" { cur = line_kv("n") }
    ev() == "proof" && line_kv("rc") ~ /^0?$/ && line_kv("result") != "fail" { proved[line_kv("kind")] = 1 }
    END {
      for (i = 1; i <= n; i++) {
        r = ord[i]; if ((r in landed) || (r in held) || dropped(r)) continue
        if (pr && kd[r] == "integrate") continue
        for (k = 1; k <= nw[r]; k++) if (!met(wt[r, k], wv[r, k])) break
        if (k > nw[r]) print r
      }
    }'
}
