#!/bin/bash
# payload/scripts/lib/reader.sh — the one reader of a run's log, `<docs>/record/<plan name>/run.log`.
#   reader_main <plan> <question> [args]   answers one question of the closed list.
# `reader_facts` folds lines into facts, in the order last set: lines equal but for `at=` are one (save a step,
# approval, waiver or criterion's proof given again, and timed hands); a later line with the same `reader_identity` replaces it;
# a discarded verdict replaces none; `cancel` retracts what it names. A question's form is `yes` (exit alone),
# `value` (`key=value` lines), `list` (facts) or `raw` (the log's own lines, read before any fold). An unknown question, no plan or a missing argument exits 2. bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
case "${BASH_SOURCE[0]}" in */*) _READER_LIB_DIR="$(cd "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)" ;; *) _READER_LIB_DIR="$(pwd -P)" ;; esac
# shellcheck source=/dev/null
. "$_READER_LIB_DIR/fields.sh"
# The checks that ran late, which are no act by hand; `turn-end` is a log's from before a late end was its stop event.
READER_LATE='/^(turn-end|agent-stop|command|dispatch)-unjudged$/'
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
reader_identity override setting
# The newest correction of a criterion's test stands.
reader_identity place ac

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
# _fe: comma-fenced events; `,,` passes all.
_READER_KIND_AWK='_fe != ",," && (substr($0, 1, 10) != "run/v1|ev=" || !index(_fe, "," substr($0, 11, index(substr($0, 11) "|", "|") - 1) ",")) { next } '
# reader_kinds <run log> <event,…> [awk options] <program> -> it over those events' lines, the held copy's if held
reader_kinds() {
  local IFS=$' \t\n' plan f=-
  line_held "$1" || return 0
  if declare -F _proof_lines_at >/dev/null 2>&1 && plan="$(_reader_plan_of "$1" 2>/dev/null)" && _proof_lines_at "$plan"; then f="$_READER_FILE"; fi
  if [ "$f" = - ]; then reader_lines "$1" "${FUNCNAME[1]}"; fi | awk -F'|' -v _fe=",$2," "${@:3:$#-3}" "$_LINE_FIELDS_AWK$_READER_KIND_AWK${!#}" "$f"
}
# reader_lines <run log> [<counted as>] -> its lines, from lib/log.sh `log_file`'s file: the log's one read by path.
reader_lines() {
  bionic_need log.sh log_file || return 0
  log_file "$1" || { [ "$?" != 3 ] || return 3; return 0; }
  [ -z "${BIONIC_COUNT:-}" ] || log_count_bytes "${2:-reader_lines}" "$_LOG_FILE"
  cat "$_LOG_FILE"
}

# A discarded run was killed, not judged: it replaces no verdict and times nothing.
_READER_VERDICT_AWK='
  function run_judged(k, r, s) { return k != "regression" && s != "" && r ~ /^(green|red|none|discarded|absent)$/ }
  function run_admitted(u, a) { return u == "" ? a + 0 : 0 }
  function run_killed(r) { return r == "discarded" }'
# first_add(X, from) keeps in FV each field's first value and returns the new names, each led by a comma.
_READER_FIRST_AWK='
  function first_add(X, from,   i, k, g, n) { for (i = from; i <= NF; i++) if ((k = index($i, "=")) > 1 && k < length($i)) {
      g = substr($i, 1, k - 1); if (!((X, g) in FV)) { FV[X, g] = substr($i, k + 1); FK[X] = FK[X] "|" g; n = n "," g } } return n }
  function first_rec(X,   n, i, F, r) { n = split(substr(FK[X], 2), F, "|"); for (i = 1; i <= n; i++) r = r "|" F[i] "=" FV[X, F[i]]; return r }'
_READER_FACTS_AWK="$_READER_VERDICT_AWK$_READER_FIRST_AWK"'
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
    # two review records are two readings, each with its own verdicts, and one given again takes back nothing it refuted
    if (named == "proof" && f["kind"] ~ /^(review|verdict)$/) id = id SUBSEP "evidence=" f["evidence"] SUBSEP f["refutes"] SUBSEP (f["verdict"] == "REFUTED")
    # a counted hand is one fact, a timed one keyed by its time; a cancel hits each
    if (t == "hand" && f["n"] != "") id = t SUBSEP "n"
    else if (t == "hand" && f["at"] != "") { act[id SUBSEP "at=" f["at"]] = id; id = id SUBSEP "at=" f["at"] }
    if (t == "cancel" && named == "hand") for (x in live) if (act[x] == id) delete live[x]
    if (t == "cancel") { delete live[id]; return }
    if (t == "verdict" && run_killed(f["result"]) && (id in live)) return
    # a step, approval or waiver given again, or a proof or verdict naming a criterion, stands at its new place
    if ((named == "step" || named == "approval" || named == "waiver" || named == "proof" && f["ac"] != "") && (id in live) && fact[id] == body) delete live[id]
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
  READER_HOT_KEY="$3" READER_PENDING="$1" LC_ALL=C awk -F'|' -v ids="$READER_IDENTITY" -v hot="$2" "$_LINE_FIELDS_AWK$_READER_FACTS_AWK"'
    BEGIN { rf_ids(ids); np = split(ENVIRON["READER_PENDING"], PL, "\n")
      for (i = 1; i <= np; i++) { $0 = PL[i]; t = line_kv("ev"); if (t == "cancel") t = line_kv("of"); if (t != "") TOUCH[t] = 1 }
      TOUCH["step"] = TOUCH["abandon"] = TOUCH["approval"] = 1 }
    $1 == "run/v1" && (t = line_kv("ev")) != "" && !(t in TOUCH) { KEPT[++seq] = $0; next }
    { rf($0) }
    END { for (i = 1; i <= np; i++) rf(PL[i]); rf_hot()
      for (q = 1; q <= seq; q++) if (q in KEPT) print KEPT[q]; else if (q in ord) print rf_line(ord[q])
      printf "%s\n%s\n%s\n|%s\nhot/v1\n", ENVIRON["READER_HOT_KEY"], RF_HS, RF_HG, RF_HK > hot; close(hot) }'
}

# A command holds only the facts its readers ask for: one begin, stop, room and late-turn count, a run by its log and head, a
# ruling, born or answer line that first sets a field; the kept folds read every line.
READER_HOLD_IDS="run=log,head,key,tree,landing,request, begin= stop= room="
_READER_FILL_AWK='
  { RB += length($0) + 1; if (cp != "") print > cp; E = line_kv("ev"); T = line_kv("at"); J = 0 }
  E == "run" { RN++ }
  E == "hand" && line_kv("what") ~ '"$READER_LATE"' { LN++ }
  E == "run" && (line_kv("log") line_kv("kind") ~ /regression|point/ || line_kv("answers") line_kv("point") != "") { J = 1 }
  E ~ /^(ruling|dispatch|decision|born|unborn|answer)$/ { f = E == "ruling" ? "id" : E == "decision" ? "entry" : E == "answer" ? "key" : "row"
    X = E SUBSEP f "=" line_kv(f); J = !(X in OS); if (J) { OS[X] = 1; FV[X, f] = line_kv(f) }
    if (E !~ /^(dispatch|decision|unborn)$/ && first_add(X, 3) ~ /,(recorded|pushed|shown)(,|$)/) J = 1 }
  E == "run" && !J { V = line_kv("log"); sub(/.*\//, "", V); sub(/[.]log$/, "", V); sub(/-[0-9]+$/, "", V); B = (V in RF_RUN) ? RF_RUN[V] : ""
    s = ""; n = split("log head key tree landing request", F, " "); for (i = 1; i <= n; i++) if ((v = line_kv(F[i])) != "") s = s "|" F[i] "=" v; RF_RUN[V] = s }
  $1 == "run/v1" && E == "approval" && (V = line_kv("key")) !~ /^standing[.]/ && V != "" && !index("," AP ",", "," V ",") { AP = AP (AP == "" ? "" : ",") V }
  $1 == "run/v1" && E == "cancel" && line_kv("of") == "approval" { s = "," AP ","; V = line_kv("key")
    if (i = index(s, "," V ",")) s = substr(s, 1, i) substr(s, i + length(V) + 2); AP = substr(s, 2, length(s) - 2) }
  E == "run" { rf("run/v1|ev=run|n=" RN "|at=" T) }
  E == "hand" && line_kv("what") ~ '"$READER_LATE"' { rf("run/v1|ev=hand|what=" line_kv("what") "|n=" LN "|at=" T); next }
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

# reader_kept <plan, run log or -> <state|lists|both> [<kind>…] -> the kept state's or lists' records, folded from the
# log's lines; `both` puts a `lists/v1` line between. 2 unread
reader_kept() {
  local src="${1:-}" part="${2:-}" t IFS=$' \t\n'
  case "$part" in state|lists|both) ;; *) printf 'reader: kept takes state, lists or both\n' >&2; return 2 ;; esac
  shift 2
  t="$(set -o pipefail; _reader_kept_text "$src" "$part" && printf x)" || return 2
  t="${t%x}"; [ -n "$t" ] || return 0
  printf '%s' "$t" | _reader_kept_pick "$part" "$@"
}
# _reader_kept_pick <part> [<kind>…] -> the records of that part, and of those kinds, of the fold's output on stdin
_reader_kept_pick() {
  local part="$1"; shift
  LC_ALL=C awk -F'|' -v part="$part" -v kinds=" $* " '
    $1 == "lists/v1" { pl = 1; if (part == "both") print; next }
    substr($0, 1, 2) == "  " { if (keep) print; next }
    { keep = (part == "both" || (part == "lists") == pl) && (kinds == "  " || index(kinds, " " $1 " ")) }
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
    t="$(set -o pipefail; _reader_fold_lines "$plan" state "$ev" | _reader_kept_pick "$part" && printf x)" || return 2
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
  _reader_fold_lines "$plan" "$2"
}
# _reader_fold_lines <plan> <part> [<event,…>] -> the kept fold over the run's lines, of those events alone when named: in a
# filled hold one program reading its copy (lib/proof.sh `_proof_lines_at`), else over the log as reader_events reads it
_reader_fold_lines() {
  if declare -F _proof_lines_at >/dev/null 2>&1 && _proof_lines_at "$1"; then _reader_kept_fold "$2" "$_READER_FILE" "${3:-}"; return; fi
  ( set -o pipefail; reader_events "$1" | _reader_kept_fold "$2" "" "${3:-}" )
}
# _reader_plan_of <plan or run log> -> the plan (lib/log.sh `_log_plan`); 2 for a log it joins to none, which is unread,
# not a run with no lines, and said by its path: a log has one name, its address, and the home's copy is not it
_reader_plan_of() {
  case "$1" in *.md) printf '%s\n' "$1"; return 0 ;; esac
  bionic_need log.sh _log_plan && bionic_need seal.sh _seal_canon || return 2
  _log_plan "$(_seal_canon "$1")" || {
    printf "reader: %s joins to no plan, so it is not read: a run's log is named by its address, <docs>/record/<run>/run.log\n" "$1" >&2
    return 2; }
  printf '%s\n' "$_LOG_PLAN"
}
# The kept fold: the flag MF (a landing event short of a field its readers need, counted by the state), and the state
# and lists. A line's fields are split once into LV, its first field of each name as line_kv finds it, and vf reads
# them there: the fold asks a line for dozens of fields, and line_kv walks every field at each ask.
_READER_MF_AWK='
  { split("", LV); for (_i = 2; _i <= NF; _i++) if ((_q = index($_i, "=")) > 1 && !(substr($_i, 1, _q - 1) in LV)) LV[substr($_i, 1, _q - 1)] = substr($_i, _q + 1)
    _e = vf("ev"); _k = vf("kind"); MF = _e ~ /^(ready|verdict|returned|published)$/ && !(_e == "published" && _k ~ /^(record|close)?$/) && !(_e == "verdict" && _k == "regression") \
    && (vf("row") == "" || iso2epoch(vf("at")) < 0 || _e == "verdict" && !run_judged(_k, vf("result"), vf("suite")) || _e == "published" && _k !~ /^(queue|hand|git)$/) }'
_READER_STATE_AWK='
  function vf(f) { return (f in LV) ? LV[f] : "" }
  function sg(k, f,   l, i) { if (!(k in SA) || !(i = index(l = SA[k] "|", "|" f "="))) return ""
    l = substr(l, i + length(f) + 2); return substr(l, 1, index(l, "|") - 1) }
  function su(k, f,   l, i, j) { if (i = index(l = SA[k] "|", "|" f "=")) { j = index(l = substr(l, i + 1), "|")
    SA[k] = substr(SA[k], 1, i - 1) substr(l, j, length(l) - j) } }
  function ss(k, f, v) { su(k, f); SA[k] = SA[k] "|" f "=" v }
  function sx(k, f, v,   o) { ss(k, f, (o = sg(k, f)) != "" ? o "," v : v) }
  function se(k, f,   o) { if ((o = sg(k, f)) ~ /-$/) ss(k, f, o sU) }
  function sn(k) { if (!(k in SA)) { SA[k] = k; SP[k] = ++SQ; SO[SQ] = k } }
  function sd(k, f, v) { if (!index("," sg(k, f) ",", "," v ",")) sx(k, f, v) }
  function sc(k, l, e,   i, F) { for (i = split(l, F, " "); i; i--) if (!e || vf(F[i]) != "") ss(k, F[i], vf(F[i])) }
  function st(k, d,   a) { sn(k = "count|of=" k); d = d == "" ? 1 : d; ss(k, "n", sg(k, "n") + d); ss(k, "at", sT)
    if ((a = sg("run", "step3")) != "" && sU > a + 0) ss(k, "after", sg(k, "after") + d) }
  function sdr(l, v,   i) { l = "," l ","; if (i = index(l, "," v ",")) l = substr(l, 1, i) substr(l, i + length(v) + 2); return substr(l, 2, length(l) - 2) }
  function sdel(p,   X) { for (X in SA) if (index(X, p) == 1) delete SA[X] }
  function sw(k, p,   i) { SA[k] = k; for (i = 3; i <= NF; i++) if ($i !~ p) SA[k] = SA[k] "|" $i }
  function srw(k, p, l,   n, i, F, V) { n = split(l, F, " "); for (i = 1; i <= n; i++) V[i] = sg(k, F[i]); sw(k, p); for (i = 1; i <= n; i++) if (V[i] != "") ss(k, F[i], V[i]) }
  function stk(r, f, v, a,   k) { if (r == "") return; k = "task|row=" r; if (a) { sn(k); sd(k, f, v) } else if (k in SA) ss(k, f, sdr(sg(k, f), v)) }
  function srb(k, b,   g, d, f, c, w, x, n, i, P) { if (sU < 0) return; g = vf("asked") + 0; d = run_admitted(vf("reused"), vf("admitted"))
    if (g && vf("reused") == "") sx(k, "gates", g "-" (d ? d : sU))
    if (b || !run_judged(vf("kind"), vf("result"), sS)) { if (b && d) sx(k, "ran", sS ":" d "-" sU ":b"); return }
    f = substr(vf("result"), 1, 1) (vf("reused") ~ /^[0-9a-f]+$/ ? "u" : ""); c = substr(sC, 1, 12) ":" sS; x = "," sg(k, "rd") ","
    if (vf("probe") ~ /^[^-]/ || sg(k, "hc") && !index("," sg(k, "oc") ",", "," substr(sC, 1, 12) ",")) f = f "p"
    else if (f == "r") { n = ""; for (i = split(sg(k, "rd"), P, ","); i; i--) if (index(P[i], substr(sC, 1, 12) ":") == 1) n = P[i] (n == "" ? "" : "," n); ss(k, "rd", n); sd(k, "rd", c) }
    else if (f == "g" && (w = index(x, "," c ","))) { f = f "t"; x = substr(x, 1, w) substr(x, w + length(c) + 2); ss(k, "rd", substr(x, 2, length(x) - 2)) }
    w = (vf("batch") != "" && (x = sg("batch|id=" vf("batch"), "rows")) != "" && x != sR) ? x : ""; gsub(",", "+", w)
    x = vf("promised") vf("actual") != "" ? ":" (vf("promised") ~ /^[0-9]+$/ ? vf("promised") : "-") ":" (vf("actual") ~ /^[0-9]+$/ ? vf("actual") : "-") : w != "" ? "::" : ""
    sx(k, d ? "ran" : "vr", sS ":" (d ? d : "") "-" sU ":" f x (w != "" ? ":" w : ""))
    if (f ~ /p/) return; if (f ~ /u/) { st("reused"); return } st(RZ[substr(f, 1, 1)]); if (f ~ /t/) st("rtg") }
  function ssm(o,   k, w, n, i, j, p, s, t, l) { sn(k = "sum|of=" sE); n = split(sg(k, "w"), w, ","); s = sg(k, "s") + 0
    for (i = n; i; i--) if (vf("turn") != "" && split(w[i], p, ":") && p[3] == vf("turn")) j = i
    if (!j) ss(k, "n", sg(k, "n") + 1); w[j ? j : ++n] = sU * 1e6 + (j ? w[j] % 1e6 : sg(k, "n")) ":" o ":" vf("turn")
    for (i = 2; i <= n; i++) for (j = i; j > 1 && w[j] + 0 < w[j - 1] + 0; j--) { o = w[j]; w[j] = w[j - 1]; w[j - 1] = o }
    for (i = 1; i <= n; i++) { split(w[i], p, ":"); j = i < n && p[2] ? int(w[i + 1] / 1e6) - int(p[1] / 1e6) : 0
      if (n - i < 16) { t += j; l = l (l == "" ? "" : ",") w[i] } else s += j }
    ss(k, "s", s); ss(k, "t", s + t); ss(k, "last", int(p[1] / 1e6)); ss(k, "on", p[2]); ss(k, "w", l) }
  function siv(k, s,   n, v, i, p) { n = split(s, v, ","); for (i = 1; i <= n; i++) if (p = index(v[i], "-")) {
    IA[k, ++IN[k]] = substr(v[i], 1, p - 1) + 0; IB[k, IN[k]] = (p == length(v[i]) ? W1 : substr(v[i], p + 1) + 0) } }
  function sput(k, a, b) { if (a < W0) a = W0; if (b > W1) b = W1; if (b > a) { nI[k]++; JA[k, nI[k]] = a; JB[k, nI[k]] = b; BB[++nb] = a; BB[++nb] = b } }
  function sheld(k, x,   i) { for (i = 1; i <= nI[k]; i++) if (JA[k, i] <= x && x < JB[k, i]) return 1; return 0 }
  function sruns(s,   n, i, y, d, o, R) { n = split(s, R, ",")
    for (i = 1; i <= n; i++) { split(R[i], y, ":"); d = substr(y[2], 1, index(y[2], "-") - 1)
      if (d != "") { IA[5, ++IN[5]] = d + 0; IB[5, IN[5]] = substr(y[2], index(y[2], "-") + 1) + 0 }
      if (y[3] == "b" || y[3] ~ /[pu]/ || (o = RZ[substr(y[3], 1, 1)]) == "absent") continue
      nr++; if (y[4] y[5] != "") sv = sv sprintf("\n  %s %s promised=%s actual=%s ratio=%s", y[1], o, (y[4] == "-" ? "-" : y[4] "s"),
        (y[5] == "-" ? "-" : y[5] "s"), (y[4] != "-" && y[5] != "-" && y[4] + 0 > 0) ? sprintf("%.2f", y[5] / y[4]) : "-") } }
  function sland(k,   K, i, j, x, P, X, m, g, y) {
    K = vf("kind"); split("", IN); split("", nI); nr = 0; sv = ""; nb = 0; g = ""
    W1 = sU; W0 = sZ != "" ? iso2epoch(sZ) : -1
    siv(1, sg(k, "returns")); siv(3, sg(k, "checks")); siv(7, sg(k, "gates")); sruns(sg(k, "ran")); sruns(sg(k, "vr"))
    P[1] = P[2] = P[3] = P[4] = 0; m = "-"
    if (K == "queue" && W0 >= 0) { BB[++nb] = W0; BB[++nb] = W1; m = sprintf("%.1f", (W1 - W0) / 60)
      for (x = 1; x <= 7; x += 2) for (i = 1; i <= IN[x]; i++) sput(x, IA[x, i], IB[x, i])
      for (i = 2; i <= nb; i++) { y = BB[i]; for (j = i - 1; j >= 1 && BB[j] > y; j--) BB[j + 1] = BB[j]; BB[j + 1] = y }
      for (i = 1; i < nb; i++) if (BB[i + 1] > BB[i]) { x = (BB[i] + BB[i + 1]) / 2
        j = sheld(1, x) ? 1 : !sheld(3, x) ? 4 : (sheld(7, x) && !sheld(5, x)) ? 2 : 3; P[j] += BB[i + 1] - BB[i]
        if (j == 2) g = g (g == "" ? "" : ",") BB[i] "-" BB[i + 1] } }
    ss(k, "l_commit", sC); ss(k, "l_kind", K); ss(k, "l_at", sT); ss(k, "l_min", K == "queue" && W0 >= 0 ? W1 - W0 : "")
    ss(k, "l_parts", m == "-" ? "" : P[4] ":" P[2] ":" P[3] ":" P[1]); ss(k, "l_runs", nr); ss(k, "l_width", m != "-" && sg(k, "width") ~ /^[0-9]+$/ ? sg(k, "width") : "")
    sn(X = "\001landing|row=" sR "|kind=" K "|ready=" (m == "-" ? "-" : sZ) "|landed=" sT)
    SA[X] = X "|minutes=" m "|runs=" nr "|queued=" (m == "-" ? "-" : sprintf("%.1f", P[4] / 60)) "|gate=" (m == "-" ? "-" : sprintf("%.1f", P[2] / 60)) \
      "|suites=" (m == "-" ? "-" : sprintf("%.1f", P[3] / 60)) "|rework=" (m == "-" ? "-" : sprintf("%.1f", P[1] / 60)) "|width=" sg(k, "l_width") "|gate-spans=" (g == "" ? "-" : g) sv }
  function sf(   X, V, W, N, i, n, F, o, H, R, Y, j, M) {
    if ($1 != "run/v1") return
    sE = vf("ev"); sR = vf("row"); sT = vf("at"); sU = iso2epoch(sT); sC = vf("commit"); sS = vf("suite")
    sK = "row|row=" sR; sY = sg(sK, "open"); sZ = sg(sK, "first"); sh = substr($0, length($1 $2) + 3)
    if (sU >= 0 && (sE == "verdict" && vf("kind") != "regression" || sE == "ready" && sZ == "") && (sg("run", "t0") == "" || sU < sg("run", "t0") + 0)) ss("run", "t0", sU)
    if (sE == "step") ss("run", "step", vf("n"))
    else if (sE == "abandon") ss("run", "gone", 1)
    else if (sE == "approval" && (V = vf("key")) ~ /^standing[.]/) { X = "rule|key=" V; if (vf("lifted") != "") delete SA[X]; else { sn(X); sc(X, "scope covers at said by"); if (sg(X, "uses") == "") ss(X, "uses", 0) } }
    else if (sE == "approval" && V != "") { sd("run", "approved", V); if (V == "step3") ss("run", "step3", (W = vf("first")) != "" ? iso2epoch(W) : sU); sn(X = "approval|key=" V); sw(X, "^key=") }
    else if (sE == "cancel" && vf("of") == "approval") { V = vf("key"); delete SA["rule|key=" V]; delete SA["approval|key=" V]; ss("run", "approved", sdr(sg("run", "approved"), V)) }
    else if (sE == "cancel" && vf("of") == "dispatch" && (X = "one|of=dispatch|row=" sR) in SA && sg(X, "name") == vf("name")) ss(X, "cancelled", 1)
    else if (sE == "cancel" && vf("of") == "hand") { W = substr(sh, 9); gsub(/\|at=[^|]*/, "", W)
      for (X in SA) if (index(X, "\001hand|") == 1 && (i = index(SA[X], "|ev=hand|"))) { V = substr(SA[X], i + 9); gsub(/\|at=[^|]*/, "", V)
        if (V == W) { sU = iso2epoch(sg(X, "at")); st("hand." sg(X, "what"), -1); delete SA[X] } } }
    if (sE == "ready") { sn(sK); se(sK, "returns"); if (sZ == "") ss(sK, "first", sT); if (sY == "") { ss(sK, "open", sT); sc(sK, "cand"); ss(sK, "suites", "") }
      sc(sK, "stalled bar until sid tree branch debt carrier commit name"); ss(sK, "rd", ""); if (sC != "") sd(sK, "oc", substr(sC, 1, 12)) }
    if (sE == "candidate") { if (sY != "") { ss(sK, "cand", sC); ss(sK, "cbase", vf("base")); ss(sK, "cat", sT); sc(sK, "stalled suites") }
      if (sK in SA) { sd(sK, "oc", substr(sC, 1, 12)); ss(sK, "hc", 1) } }
    if (sE == "stalled" && sY != "") { ss(sK, "stalled", sT); for (X in SA) if (index(X, "seen|row=" sR "|") == 1) ss(X, "nones", "")
      ss("run", "told", N = sg("run", "told") + 1); sn(X = "told|row=" sR); SA[X] = X "|seq=" N "|" $0 }
    if (sE == "check" && sZ != "") { X = vf("state"); if (X == "start" && sg(sK, "checks") !~ /-$/) sx(sK, "checks", sU "-"); if (X == "stop") se(sK, "checks") }
    if (sE == "verdict") { V = vf("result"); st("verdict")
      sn(X = "verdict|row=" (vf("kind") == "regression" ? "" : sR) "|suite=" sS); ss(X, "n", sg(X, "commit") == sC ? sg(X, "n") + 1 : 1)
      ss(X, "commit", sC); ss(X, "result", V); sc(X, "at tree log"); ss(X, "o", sg("count|of=verdict", "n"))
      for (i = split("admitted kind whole promised actual", F, " "); i; i--) if (index($0, "|" F[i] "=")) ss(X, F[i], vf(F[i])); else su(X, F[i])
      if (sY != "") { sn(X = "seen|row=" sR "|commit=" sC "|suite=" sS); ss(X, "result", V); ss(X, "log", W = vf("log")); if (V == "none") sx(X, "nones", W) }
      if (sZ != "") { srb(sK); ss(sK, "runs", sg(sK, "runs") + 1); if (V != "absent" && (W = vf("width")) ~ /^[0-9]+$/) ss(sK, "width", W) }
      if (vf("batch") != "" && (X = "batch|id=" vf("batch")) in SA) for (i = split(sg(X, "rows"), F, ","); i; i--) if (F[i] != sR && sg(H = "row|row=" F[i], "first") != "") srb(H, 1)
      W = sS; sub(/.*\//, "", W); X = "gr|suite=" W; if (V ~ /^(green|red)$/) { sn(X); ss(X, "result", V); ss(X, "commit", sC); ss(X, "o", sg("count|of=verdict", "n")) }
      if (V == "green" && (vf("admitted") ~ /^[0-9]+$/ || !index($0, "|admitted=") || vf("kind") == "regression") && !((o = sg(X, "gat")) != "" && sT != "" && sT < o)) { sn(X); ss(X, "gat", sT); ss(X, "gn", SLN) } }
    if (sE == "returned" && sY != "") { se(sK, "checks"); sx(sK, "returns", sU "-"); sc(sK, "why log") }
    if (sE ~ /^(returned|published)$/) { sdel("seen|row=" sR "|"); if (sY != "") { ss(sK, "open", ""); ss(sK, "close", sE); ss(sK, "closed", sT); delete SA["told|row=" sR] } }
    if (sE == "published") { if (vf("kind") ~ /^(queue|hand|git)$/ && sR != "" && sU >= 0) { st("landed"); sland(sK); ss(sK, "oc", ""); ss(sK, "hc", "")
        if (vf("kind") == "hand") { st("landed.hand"); sn("\001hand|n=" SLN "|" $2 "|" sh) } }
      X = "pub|" (sR != "" ? "row=" sR : "part=" vf("part")); W = sg(X, "first"); if (W == "" && vf("kind") != "") W = sT; sn(X); SA[X] = X "|first=" W "|n=" SLN "|" sh
      if (sZ != "") { se(sK, "checks"); for (i = split("runs width vr ran gates checks returns first", F, " "); i; i--) ss(sK, F[i], ""); ss(sK, "landed", sC) } }
    if (sE == "published" && sY != "")
      for (X in SA) if (index(X, "batch|id=") == 1) { n = split(sg(X, "rows"), F, ","); for (i = 1; i <= n; i++) if (sg("row|row=" F[i], "open") != "") break; if (i > n) delete SA[X] }
    if (sE == "batch") { sn(X = "batch|id=" vf("id")); ss(X, "rows", vf("rows")); if (sU >= 0) for (i = split(vf("rows"), F, ","); i; i--)
      if (sg(H = "row|row=" F[i], "first") != "" && sg(H, "checks") !~ /-$/) sx(H, "checks", sU "-") }
    if (sE == "drain" && vf("state") == "stop" && sU >= 0) for (X in SA) if (index(X, "row|row=") == 1 && sg(X, "checks") ~ /-$/) se(X, "checks")
    # The follower names each log it writes on its run line, so a proof citing any other log is of a run made by hand.
    if (sE == "run" && vf("starter") == "follower") FL[vf("log")] = 1
    if (sE == "proof" && vf("kind") == "regression" && NP++) { for (i = split(vf("evidence"), F, ","); i && (F[i] in FL); i--) ; if (i || !(1 in F)) st("second") }
    if (sE == "proof" && vf("kind") == "inherited") sn("inherited|" sh)
    else if (sE == "proof") { sn(X = "proof|kind=" vf("kind") "|question=" vf("question") "|ac=" vf("ac") "|scope=" vf("scope") "|point=" vf("point"))
      V = sg(X, "evidence"); W = V == vf("evidence") || V == "" || vf("kind") != "review" ? "" : sg(X, "head") ":" V
      # A move to fixed answers the readings before it.
      if (vf("kind") == "review") for (Y in SA) if (index(Y, "proof|kind=review|") == 1 && sg(Y, "evidence") == vf("evidence") && sg(Y, "head") != vf("head") && (R = sg(Y, "moved")) ~ /:fixed:/) {
        gsub(/:fixed:[^:,]*/, "&:read", R); gsub(/:read:read/, ":read", R); ss(Y, "moved", R) }
      srw(X, "^(kind|question|ac|scope|point)=", (V == vf("evidence") ? "bound moved " : "") "was"); if (W != "") sx(X, "was", W); ss(X, "n", SLN) }
    if (MF) st("malformed")
    if (sE ~ /^(ready|published|returned)$/) { delete SA[X = "ret|row=" sR]; if (sE == "returned") { sn(X); SA[X] = X "|" $0 } }
    if (sE == "check" && vf("state") == "waiting") { sn(X = "wait|row=" sR); SA[X] = X "|run/v1|ev=check|state=waiting|row=" sR "|on=" vf("on") "|req=" vf("req") }
    if (sE ~ /^(ready|candidate|verdict|returned|published)$/) delete SA["wait|row=" sR]
    if (sE == "standing") { ss("run", "told", N = sg("run", "told") + 1); sn(X = "standing|suite=" sS "|head=" vf("head")); sc(X, "cause at against log"); ss(X, "seq", N); ss(X, "n", SLN) }
    if (sE ~ /^(drop|tree)$/ && sR != "") { sn(X = "task|row=" sR); if (sE == "drop") ss(X, "dropped", 1); else { ss(X, "tree", vf("path")); sc(X, "branch base") } }
    if (sE == "admitted") { sn(X = "debt|id=" vf("id")); sc(X, "at token suite head branch row") }
    if (sE == "void") delete SA["debt|id=" vf("id")]
    if (sE == "run") { st("run"); if (vf("card") != "") sn("\001whole|n=" SLN "|" sh) }
    if (sE == "hand" && (W = vf("what")) ~ '"$READER_LATE"') { st("late")
      # An older log wrote the stop event in the first check, so a turn end late in or before it has this line alone.
      if (W == "turn-end-unjudged" && vf("event") != "SubagentStop") { st("late.turn-end"); if (vf("duty") ~ /^(stop_fill_ledger|start)?$/) st("turn-end") } }
    else if (sE == "hand") { st("hand." W); sn("\001hand|n=" SLN "|" $2 "|" sh); if (vf("needs") == "person") st("needs")
      if (W == "commit-unjudged" && sC != "") { sn(X = "unjudged|commit=" sC); ss(X, "at", sT) }
      if (W == "bypass") for (X in SA) if (index(X, "unjudged|") == 1 && index(vf("act"), sg(X, "commit"))) delete SA[X] }
    if (sE == "waiver") { st("waiver"); sn("\001waiver|" sh) }
    if (sE == "finding") { st("finding"); sn(X = "\001finding|ref=" (R = vf("ref"))); W = vf("to")
      ss(X, "state", W == "fixed" ? "fixed" : W ~ /^defer/ ? "deferred" : "open"); if (sg(X, "stated") == "") ss(X, "stated", sT); sc(X, "to severity reach title by row", 1)
      if (vf("stated") != "") ss(X, "said", vf("stated")); if (W == "deferred" || W == "defer" && vf("severity") != "") ss(X, "deferred", 1)
      if (M = vf("by") != "" && sT ~ /^[0-9][0-9][0-9][0-9]-/ && (W == "fixed" ? sR ~ /^T[0-9]+$/ : W ~ /^(defer|fix)$/) && !(vf("stated") != "" && vf("why") vf("severity") == "" && W == sg(X, "mto"))) {
        for (i = split("to by words why row of said check run read shared", F, " "); i; i--) ss(X, "m" F[i], vf(F[i])); ss(X, "mat", sT)
        if (W != "fixed") ss(X, "mcall", W ":" vf("by")) }
      if (W != "" && W != "deferred") { if ((V = sg(X, "xto")) ~ /^(fixed|carried)$/) stk(sg(X, "xrow"), "settled", R ":" V); if (W ~ /^(fixed|carried)$/ && vf("by") != "landing") stk(sR, "settled", R ":" W, 1)
        ss(X, "xto", W); ss(X, "xrow", sR) }
      if (W != "" && (i = index(R, "#"))) for (Y in SA) if (index(Y, "proof|kind=review|") == 1 && sg(Y, "evidence") == substr(R, 1, i - 1)) { ss(Y, "bound", 1)
        if (M) { n = substr(R, i + 1); V = ""; for (j = split(sg(Y, "moved"), H, ","); j; j--) if (index(H[j], n ":") != 1) V = H[j] (V == "" ? "" : ",") V; ss(Y, "moved", V (V == "" ? "" : ",") n ":" W (W == "fixed" ? ":" sR : "")) } } if (W == "fixed" && vf("by") == "landing") { ss(X, "lrow", sR); ss(X, "landing", vf("landing")) }
      if (W == "fixed" && vf("by") != "landing") { if (!(("pub|row=" sR) in SA)) st("fixed.unplaced"); else if ((o = sg("pub|row=" sR, "first")) != "" && sT > o) st("fixed") } }
    if (sE == "instruct") { X = "instruct|id=" vf("id"); V = vf("act"); if (V == "given") { sn(X); srw(X, "^id=", "disposed dto dref") } else if (V == "lifted") delete SA[X]
      else if (V == "disposed" && X in SA) { ss(X, "disposed", 1); ss(X, "dto", vf("to")); ss(X, "dref", vf("ref")) } }
    # An end of a turn is counted once, when it is over: at its stop, or at the next begin of a session where it had none.
    if (sE == "begin" && vf("what") == "stop") { X = "begun|session=" vf("session"); if (X in SA) { st("turn-end"); st("late"); st("late.turn-end") }
      sn(X); ss(X, "at", sT) }
    if (sE == "stop") { delete SA["begun|session=" vf("session")]; st("turn-end"); if (vf("late") != "") { st("late"); st("late.turn-end") } }
    if (sE ~ /^(stop|room|order|handoff|step)$/) { sn(X = "last|of=" sE); SA[X] = X "|" sh; if (sE ~ /^(stop|room)$/ && sU >= 0) ssm(sE == "stop" ? vf("idle") != "" : vf("free") + 0 > 0 && vf("waiting") + 0 > 0) }
    if ((V = vf("by")) ~ /^standing[.]/ && (X = "rule|key=" V) in SA) { ss(X, "uses", sg(X, "uses") + 1); ss(X, "last", sT); if (!index("," sg(X, "used"), "," (W = vf("key")) "@")) sx(X, "used", W "@" substr(sT, 1, 10)) }
    if (sE == "decision") { sn(X = "\001decision|entry=" vf("entry")); sw(X, "^entry=")
      sn(X = "last|of=decision"); V = vf("d"); W = vf("entry"); sub(/^D/, "", V); sub(/^[^0-9]*/, "", W)
      if (V ~ /^[0-9]+$/ && V + 0 >= substr(sg(X, "d"), 2) + 0) ss(X, "d", "D" V); if (W ~ /^[0-9]+$/ && W + 0 >= sg(X, "entry") + 0) ss(X, "entry", W) }
    if (sE == "ruling" && ("\001ruling|id=" vf("id")) in SA) return
    if (sE ~ /^(ruling|dispatch|born|unborn|answer)$/) { F[1] = sE == "ruling" ? "id" : sE == "answer" ? "key" : "row"
      sn(X = "one|of=" sE "|" F[1] "=" vf(F[1])); if (sE ~ /^(dispatch|unborn)$/) { W = sh; sub("[|]?" F[1] "=[^|]*", "", W); SA[X] = X (W == "" || substr(W, 1, 1) == "|" ? "" : "|") W }
      else { FV[X, F[1]] = vf(F[1]); first_add(X, 3); SA[X] = X first_rec(X) }
      if (sE == "ruling" && sg(X, "shown") != "") { W = "\001ruling|id=" vf("id"); sn(W); SA[W] = W substr(SA[X], length(X) + 1); delete SA[X] } }
    if (sE == "ask") { if ((V = vf("key")) ~ /^approve:D[0-9]+$/) V = "decide:" substr(V, 9); sn(X = "ask|key=" V "|round=" (R = (W = vf("round")) == "" ? 1 : W))
      if (sg(X, "state") == "") { ss(X, "state", "open"); ss(X, "sent", "-") } if (sg(X, "opened") == "" && vf("reply") == "") ss(X, "opened", sT)
      sc(X, "sent title prompt", 1); ss(X, "raw", vf("key")); if (vf("answer") != "") ss(X, "answered", sT)
      if (vf("reply") != "") { sn(W = "\001round|key=" V "|round=" R); SA[W] = W "|opened=" sg(X, "opened") "|at=" sT "|answered=" sg(X, "answered") "|by=" vf("reply"); W = V; sub(/:.*/, "", W); if (V ~ /^decide:goal:/) W = "goal"; sn(H = "asked|kind=" W); ss(H, "n", sg(H, "n") + 1); o = iso2epoch(sg(X, "opened"))
        if (o >= 0 && sU >= 0) ss(H, "wait", sg(H, "wait") + int((sU - o) / 60)); ss(H, "stops", sg(H, "stops") + (sg(X, "sent") != "-"))
        if ((Y = sg("run", "step3")) != "" && (o < 0 ? sU > Y + 0 : o > Y + 0)) { ss(H, "n_after", sg(H, "n_after") + 1); if (o >= 0 && sU >= o) ss(H, "secs_after", sg(H, "secs_after") + sU - o); else ss(H, "untimed", 1) }
        sn(H = "asked|kind=all"); ss(H, "n", sg(H, "n") + 1)
        if (o >= 0 && sU >= 0) { W = sg(H, "wend") + 0; if (o < W) o = W; if (sU > o) ss(H, "secs", sg(H, "secs") + sU - o); if (sU > W) ss(H, "wend", sU); ss(H, "wait", int(sg(H, "secs") / 60)) }
        delete SA[X] } } }
  BEGIN { RZ["g"] = "green"; RZ["r"] = "red"; RZ["n"] = "none"; RZ["d"] = "discarded"; RZ["a"] = "absent"
    SKINDS = "run count asked sum last begun row task pub seen ret wait batch verdict gr standing told proof inherited ask rule approval instruct debt one unjudged"
    LKINDS = "finding hand landing waiver ruling decision round whole"
    sn("run"); ss("run", "step", ""); ss("run", "gone", 0); ss("run", "approved", ""); ss("run", "told", 0) }
  { SLN++; sf() }
  END { for (X in SA) if (index(X, "standing|") == 1) { zb = sg(X, "suite"); sub(/.*\//, "", zb); zg = sg(zy = "gr|suite=" zb, "gat"); zs = sg(X, "at")
      if (sg(zy, "gn") != "" && (zg != "" && zs != "" && zg != zs ? zg > zs : sg(zy, "gn") + 0 > sg(X, "n") + 0)) delete SA[X] }
    n = split(SKINDS, F, " "); for (j = 1; j <= n; j++) for (i = 1; i <= SQ; i++) if ((X = SO[i]) in SA && SP[X] == i && (index(X, F[j] "|") == 1 || X == F[j])) print SA[X]
    print "lists/v1"
    n = split(LKINDS, F, " "); for (j = 1; j <= n; j++) for (i = 1; i <= SQ; i++) if ((X = SO[i]) in SA && SP[X] == i && index(X, "\001" F[j] "|") == 1) print substr(SA[X], 2) }'
# _reader_kept_fold <part> [<file> [<event,…>]] -> the kept fold over the lines on stdin, or the file's, or the file's lines
# of those events alone: one program for every part, reading the file itself, the events its first rule.
_reader_kept_fold() {
  bionic_need time.sh iso_epoch || return 2
  LC_ALL=C awk -F'|' -v _fe=",${3:-}," "$_LINE_FIELDS_AWK$_READER_KIND_AWK$_TIME_ISO_AWK$_READER_FACTS_AWK$_READER_MF_AWK$_READER_STATE_AWK" ${2:+"$2"}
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
    else _reader_untold "$plan" >&2; fi
    rc=$?
    [ "$pf" = on ] || set +o pipefail
    return "$rc"
  done
  printf 'reader: no question %s. usage: reader <plan> <question> [args]; the questions:\n' "'$q'" >&2
  reader_list >&2
  return 2
}

# _reader_untold <plan> -> 2 and why the facts did not load: lib/log.sh's refusal of a stale copy, else line_untold's.
_reader_untold() {
  local rc=0
  bionic_need log.sh log_file && log_file "$(reader_log "$1" 2>/dev/null)" || rc=$?
  [ "$rc" = 3 ] || { line_untold; return; }
  printf 'reader: REFUSED — %s\n' "$LOG_STALE"; return 2
}

# _reader_at <plan> -> 0 with the facts ready: _READER_AT_FILE in a hold, else _PROOF_FACTS, and _PROOF_RF_IX; 1 unread
_READER_AT_FILE=""
_reader_at() {
  _READER_AT_FILE=""
  bionic_need proof.sh _proof_facts_hold || return 1
  if _proof_held_dir; then _proof_facts_hold "$1" && [ -n "$_PROOF_FACTS_KEY" ] || return 1; _READER_AT_FILE="$_PROOF_HELD_FOLD"; return 0; fi
  _proof_folded "$1" && [ -n "$_PROOF_FACTS_KEY" ]
}
_reader_answer() {  # <function> <plan> [args] -> its answer over those facts
  case "$1" in
    reader_q_step) _reader_hot_take "$_PROOF_RF_IX"; reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
    reader_q_approved) _reader_hot_take "$_PROOF_RF_IX"; reader_v_approved "$2" "${3:-}"; return ;;
  esac
  ( reader_facts() { if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PROOF_RF_IX"; else proof_facts_read "$_READER_AT_FILE" "$_PROOF_FACTS"; fi; }
    "$@" )
}

_reader_needs() {  # <question> <usage> <value> -> 0 given, else 2 with the usage
  [ -n "$3" ] && return 0
  printf 'reader: usage: reader <plan> %s %s\n' "$1" "$2" >&2; return 2
}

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
  bionic_need log.sh log_file || return 2
  log_file "$log" || { [ "$?" != 3 ] || printf 'reader: REFUSED — %s\n' "$LOG_STALE" >&2; return 2; }
  reader_lines "$log" reader_q_log | LC_ALL=C awk -F'|' -v a="$a" -v b="$b" -v _fe=",$ev," -v t="$t" "$_READER_AWK"'
    NR < a + 0 || (b + 0 && NR > b + 0) { next } '"$_READER_KIND_AWK"'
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
# The requirements' and spec's approvals stand only while the file is as summed, or no sum was named.
reader_q_approved() {  # <plan> <key> -> 0 when an approval of <key> stands
  _reader_needs approved '<key>' "${2:-}" || return 2
  local t _READER_HOT_STEP _READER_HOT_GONE _READER_HOT_KEYS
  t="$(reader_facts "$1" -)" || return
  _reader_hot "$t"; reader_v_approved "$@"
}
reader_v_approved() {  # <plan> <key> -> the same, from the facts noted last
  _reader_needs approved '<key>' "${2:-}" || return 2
  case "$_READER_HOT_KEYS" in *"|$2|"*) ;; *) return 1 ;; esac
  case "$2" in step1|step2)
    bionic_need plan.sh plan_step_changed || return 2
    [ "$(plan_step_document "$1" "${2#step}")" = "$1" ] || ! plan_step_changed "$1" "${2#step}" || return 1 ;;
  esac
  return 0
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
function ask_line(k, r, st, se, op, ti, pr, by, cl, rd, ad, ev, an, ms, ps) {
  if (st == "open") printf "run/v1|ev=ask|key=%s|state=open|sent=%s|at=%s|title=%s|prompt=%s", k, se, op, ti, pr
  else printf "run/v1|ev=ask|key=%s|state=closed|by=%s|at=%s|opened=%s|sent=%s%s", k, by, cl, op, se, (ms != "" ? "|message=" ms : "")
  printf "|round=%s%s%s%s\n", r, (rd != "" ? "|answer=" rd "|answered=" ad "|event=" ev : ""), (an != "" ? "|answers=" an : ""), (ps != "" ? "|plan_sum=" ps : "") }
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

# A whole run's result: the follower's own event, else a regression proof. Every reader of one is made from these two.
_READER_WHOLE_EV=follow
_READER_WHOLE_PROOF=regression
_READER_WHOLE_AWK='function whole_result() { return ev() == "'"$_READER_WHOLE_EV"'" || ev() == "proof" && line_kv("kind") == "'"$_READER_WHOLE_PROOF"'" }
'
# reader_ask_rounds <plan|-> -> each ask round (key, round) as one line, open until its reply. `-` reads stdin.
reader_ask_rounds() (  # <plan|-> -> one line per round; 2 unreadable
  set -o pipefail
  [ "${1:-}" != - ] || { _reader_rounds -; exit; }
  if declare -F _proof_rounds >/dev/null 2>&1 && _proof_rounds "$1"; then exit; fi
  reader_events "$1" | _reader_rounds -
)
_reader_rounds() {  # <file|->
  awk -F'|' "$_READER_AWK$_READER_ASK_AWK"'
    ev() == "ask" { i = ask_round(); a = line_kv("at")
      if (!(i in ST)) { ord[++m] = i; ST[i] = "open"; SE[i] = "-" }
      # opened is the first act that is no close
      if (!(i in OS) && line_kv("reply") == "") { OS[i] = 1; OP[i] = a }
      if ((v = line_kv("sent")) != "") SE[i] = v
      if ((v = line_kv("title")) != "") TI[i] = v
      if ((v = line_kv("prompt")) != "") PR[i] = v
      # the answers it states; a round older code opened holds none
      if ((v = line_kv("answers")) != "") AN[i] = v
      if ((v = line_kv("plan_sum")) != "") PS[i] = v
      if ((v = line_kv("answer")) != "") { RD[i] = v; AD[i] = a; EV[i] = line_kv("event") }
      if ((v = line_kv("reply")) != "") { ST[i] = "closed"; BY[i] = v; CL[i] = a; MS[i] = line_kv("message") } }
    END { for (j = 1; j <= m; j++) { i = ord[j]; split(i, p, SUBSEP); ask_line(p[1], p[2], ST[i], SE[i], OP[i], TI[i], PR[i], BY[i], CL[i], RD[i], AD[i], EV[i], AN[i], MS[i], PS[i]) } }' "$1"
}

# holds, stop, status and ready also read the Tasks table through lib/plan-read.sh.
reader_identity finding ref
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
# `_row_name`, `_row_dispatch`, `_row_commit`, `_row_tree`, `_row_tree_nr`, `_row_tree_held` (the last timed).
_READER_ROW_AWK='
{ _r = line_kv("row"); _e = (_r == "") ? "" : ev() }
_r != "" && !(_r in _row_seen) { _row_seen[_r] = 1; _row_order[++_rows] = _r }
_e == "dispatch" { _row_dispatch[_r] = $0 }
# an untimed dispatch sets the state only while no other fact of the row stands
_e == "dispatch" && line_kv("at") == "" { if (!(_r in _row_state)) _row_state[_r] = "dispatched"; _e = "" }
_e == "dispatch" { _row_state[_r] = "dispatched"; _row_held[_r] = "active"; _row_name[_r] = line_kv("name") }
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

_reader_of() {  # <plan> <type>[,…] [<field> <value>] -> its standing facts by type
  reader_facts "$1" | awk -F'|' -v t="$2" -v k="${3:-}" -v v="${4:-}" "$_READER_AWK"'
    BEGIN { n = split(t, T, ","); for (i = 1; i <= n; i++) w[T[i]] = i }
    (ev() in w) && (v == "" || line_kv(k) == v) { o[w[ev()]] = o[w[ev()]] $0 "\n" }
    END { for (i = 1; i <= n; i++) printf "%s", o[i] }'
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
reader_q_debts() {  # <plan> -> each admitted red no void names
  reader_facts "$1" | awk -F'|' "$_READER_AWK"'
    { e = ev(); id = line_kv("id") }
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

# reader_turn_ends <plan> <now, epoch> -> `<out of time> <all>`, the ends of the run's own turns; 2 unread. One begun longer
# ago than the hook's registered limit, with no stop, was killed; a younger one still runs, in neither figure.
# It starts no program over a kept state: every tick and every report asks it.
reader_turn_ends() {
  local t l v late=0 all=0 SC_S=""
  bionic_need ceilings.sh sc_deadline && sc_deadline stop && bionic_need time.sh iso_epoch && t="$(_reader_kept_text "$1" state)" || return 2
  while IFS= read -r l; do
    v="${l#*|n=}"; v="${v%%|*}"
    case "$l" in
      'count|of=turn-end|'*) all=$((all + v)) ;;
      'count|of=late.turn-end|'*) late=$((late + v)) ;;
      'begun|'*) v="$(iso_epoch "${l##*|at=}")" && [ $(($2 - v)) -gt $((SC_S + SC_MARGIN_S)) ] && all=$((all + 1)) late=$((late + 1)) ;;
      'row|'*|lists/v1) break ;;
    esac
  done <<< "$t"
  printf '%s %s\n' "$late" "$all"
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

# A row is ordered when words of the person's that the log holds name it: a standing instruction given it as its home
# (`instruct dispose I<n> mechanism <row>`), or a decision they ruled that it waits on, by the plan's `approval:D<n>` or
# by the put that holds it. The orchestrator's own ruling or instruction is no word of theirs, and a later put of the decision reopens it.
reader_question ordered list reader_q_ordered
reader_q_ordered() {  # <plan> -> `<commit><TAB><row>` per landing of a row the person ordered
  { plan_read_waits "$1" 2>/dev/null; printf '\034\n'; reader_facts "$1"; } | awk -F'|' "$_READER_AWK"'
    $0 == "\034" { facts = 1; next }
    !facts { split($0, w, "\t"); if (w[2] == "wait" && w[3] ~ /^approval:D[0-9]+$/) waits[w[1], substr(w[3], 10)] = 1; next }
    ev() == "instruct" { i = line_kv("id"); a = line_kv("act")
      if (a == "given") { if (line_kv("by") != "orchestrator") given[i] = 1 }
      else if (a == "lifted") delete given[i]
      else if (a == "disposed" && line_kv("to") == "mechanism") home[i] = line_kv("ref") }
    ev() == "decision" { d = line_kv("d"); v = line_kv("verb")
      if (v == "put") { held[d] = " " line_kv("holds") " "; ruled[d] = 0 }
      else ruled[d] = (v == "ruled" && line_kv("by") != "orchestrator" && line_kv("said") != "no") }
    ev() == "published" && line_kv("commit") != "" && line_kv("row") != "" { lc[++n] = line_kv("commit"); lr[n] = line_kv("row") }
    END {
      for (i in given) if (i in home) ord[home[i]] = 1
      for (d in ruled) if (ruled[d]) { for (k = 1; k <= n; k++) if (((lr[k], d) in waits) || index(held[d], " " lr[k] " ")) ord[lr[k]] = 1 }
      for (k = 1; k <= n; k++) if (lr[k] in ord) print lc[k] "\t" lr[k]
    }'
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

reader_question correction value reader_q_correction
reader_q_correction() { _reader_last "$1" correction; }  # <plan> -> the newest correction's fields, `ev=` dropped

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
  plan_read_criterion "$1" "$2"
}

reader_question cell value reader_q_cell
reader_q_cell() {  # <plan> <criterion> -> state=, by= what discharges it, correction= its test's; 1 not in the plan
  _reader_needs cell '<criterion>' "${2:-}" || return 2
  local all
  all="$(_RC_ASK=cell reader_cells "$1")" || return
  printf '%s\n' "$all" | awk -F'\037' -v c="$2" '
    $1 == c { print "state=" $2; if ($3 != "") print "by=" $3; if ($9 != "") print "correction=" $9; f = 1; exit }
    END { exit !f }'
}

# A step's facts, one `key: value` a line in the document's own words: no column padded, no line folded or cut. The
# document is the one the step's approval sums (lib/plan.sh `plan_step_document`), named last, as the approval ends on
# sending it; a setting says where it comes from.
reader_question facts list reader_q_facts
reader_q_facts() {  # <plan> <step0|step1|step2|step3> -> the facts; 2 a usage, or a document its parse refuses
  local n="${2#step}" doc
  case "${2:-}:$#" in step[0-3]:2) ;; *) printf 'reader: usage: reader <plan> facts step0|step1|step2|step3\n' >&2; return 2 ;; esac
  bionic_need run.sh rigor_print && bionic_need plan.sh plan_step_document && bionic_need units.sh units_rows && bionic_need roots.sh archive_root || return 2
  doc="$(plan_step_document "$1" "$n")"
  [ "$n" = 0 ] || plan_read_doc "$2" "$doc" || { printf 'reader: facts %s refused — %s: %s\n' "$2" "$doc" "$PLAN_DOC_ERR" >&2; return 2; }
  printf 'goal: %s\n' "$(plan_goal_paragraph "$doc")"
  "_reader_facts$n" "$1" "$doc" && printf 'group: Document\ndocument: %s\n' "$doc"
}
# The settings a step's facts print: a `<Name>:` word opens a group, each other word is a setting. `marks` stands for the
# header's lines that are no setting, and the recorded overrides.
_READER_BRANCHES="Branches: working-branch base-sha integration-branch merges"
_READER_CONFIG="Run: name seed intent rigor regression whole-run project-regression review-cadence fix-policy scale scale-recommendation
 epic wave release goals forecast fix-forecast passes overrun-${PLAN_BUDGETS// / overrun-} tests-growth-reason marks
 $_READER_BRANCHES Paths: project docs tmp archive-root requirements spec adrs
 Shape: surface_type language has_ui multi_agent deploy_target environments parallel-budget
 Gates: walk architecture architecture-reason design-interview permission-answers permission-screen screen-commands notify Models: model_plan"
# Names an old header may hold that no program reads, so the facts pass over them.
_READER_RETIRED="use_worktree cleanup_on_finish"
_reader_settings() {  # <plan> <list> -> `<setting>: <value> · <source>[ · <what it means>]`, or `not declared`
  local h k v s w root lvl
  h=$'\n'"$(plan_read_header "$1")"$'\n'; root="$(plan_read_root "$1")"
  lvl="$(rigor_level "$(plan_frontmatter_get "$1" rigor)" 2>/dev/null)"
  for k in $2; do
    v=""; w=""; s="from the plan"
    case "$h" in *$'\n'"$k="*) v="${h#*$'\n'"$k="}"; v="${v%%$'\n'*}" ;; esac
    case "$k:$v" in
      *::) printf 'group: %s\n' "${k%:}"; continue ;;
      name:) v="${1##*/}"; v="${v%.plan.md}"; s="from the plan's file name" ;;
      rigor:?*) w="$(rigor_print "$v" 2>/dev/null)"; w="${w#*(}"; w="${w%)}"; w="${w/mind/reviewer}"
        s="$(scale_cell "$(plan_frontmatter_get "$1" scale)" rigor 2>/dev/null)"
        [ -z "$s" ] || w="${w:+$w · }$([ "$s" = "$v" ] && echo "the scale's default" || echo "not the scale's default, which is $s")"
        s="from the plan" ;;
      regression:) v="$(plan_regression_at "$1")"; s="not declared" ;;
      whole-run:) k="whole run"; v="$(plan_regression_clause "$(plan_regression_at "$1")" "$root")"; s="" ;;
      project-regression:) k="project regression"; v="$(config_value "$root" regression "")"; s="from config.yaml" ;;
      review-cadence:) v="${lvl:+$REVIEW_CADENCE_DEFAULT}"; s="from the rigor" ;;
      fix-policy:) v="${lvl:+$FIX_POLICY_DEFAULT}"; s="from the rigor" ;;
      marks:) _reader_marks "$1" "$h"; continue ;;
      merges:) k="Step 8 merges into"; v="$(plan_integration_branch "$1")"; s="" ;;
      project:) v="$root"; s="" ;;
      docs:) v="${root:+$(docs_root "$root")}"; s="" ;;
      tmp:) v="${root:+$(tmp_root "$root")}"; s="by default" ;;
      archive-root:) v="${root:+$(archive_root "$root")}"
        s="$([ -n "$(config_value "$root" archive-root "")" ] && echo from config.yaml || echo by default)" ;;
      multi_agent:true) w="multi-agent, tiered dispatch" ;;
      multi_agent:false) w="single-thread" ;;
      design-interview:false*) w="waived" ;;
      design-interview:*) w="required" ;;
      permission-*|screen-commands:*) v="$(config_value "$root" "$k" "")"; s="from config.yaml"
        [ -n "$v" ] || { s="by default"; v=on; [ "$k" != screen-commands ] || v="none listed"; }
        [ "$k" != permission-screen ] || w="$(_reader_screen "$root")" ;;
      notify:) ! bionic_need owed.sh owed_unheard || owed_unheard || echo 'notify: confirmed'; continue ;;
      model_plan:*) _reader_models "$v"; continue ;;
    esac
    printf '%s: %s\n' "$k" "${v:-not declared}${v:+${s:+ · $s}}${w:+ · $w}"
  done
}
_reader_screen() {  # <root> -> what an off in its settings comes to; nothing for an on
  bionic_need seal.sh screen_state || return 0
  ! screen_state "$1" || echo confirmed
  [ "$SCREEN_STATE" != unconfirmed ] || echo "written but not confirmed: the screen is on; to confirm it, have Claude write the settings file again and answer yes at the prompt"
}
_reader_marks() {  # <plan> <header lines>
  printf '%s' "$2" | awk -v known=" ${_READER_CONFIG//$'\n'/ } $_READER_RETIRED " '{ e = index($0, "="); k = substr($0, 1, e - 1) }
    e && !index(known, " " k " ") { print k ": " substr($0, e + 1) " · from the plan" }'
  _reader_of "$1" override | awk -F'|' "$_READER_AWK"'{ printf "override %s: %s · by %s · at %s\n", line_kv("setting"), line_kv("value"), line_kv("by"), line_kv("at") }'
}
_reader_models() {  # <model_plan> -> a line a role: the plan's word, else its role file's
  local mp=";${1//[[:space:]]/}" f k m e
  case "$mp" in *";orchestrator="*) ;; *) echo 'model orchestrator: not declared' ;; esac
  printf '%s\n' "${mp//;/$'\n'}" | awk -F= '$1 != "" { print "model " $1 ": " ($2 == "" ? "not declared" : $2 " · from the plan") }'
  for f in "$_READER_LIB_DIR"/../../agents/*.md; do
    k="${f##*/}"; k="${k%.md}"
    case "$mp" in *";$k="*) continue ;; esac
    [ -f "$f" ] || continue
    m="$(awk '/^model:/ { print $2; exit }' "$f")"; e="$(awk '/^effort:/ { print $2; exit }' "$f")"
    printf 'model %s: %s · from the role file\n' "$k" "${m:-unknown}${e:+-$e}"
  done
}
_reader_facts0() { _reader_settings "$1" "$_READER_CONFIG"; }  # <plan>
_reader_facts1() {  # <plan> <requirements>
  local cont
  printf '%s\n' "group: Requirements" ${PLAN_DOC_RROW[@]+"${PLAN_DOC_RROW[@]}"} | awk -F'\t' 'NF < 2 { print; next }
    { print $1 ": " $2; print $1 " says: " ($4 == "" ? "nothing stated" : $4); print $1 " criteria: " $3 }'
  echo 'group: Not doing'
  printf 'not doing: %s\n' ${PLAN_DOC_ND[@]+"${PLAN_DOC_ND[@]}"} | /usr/bin/grep -v '^not doing: $'
  echo 'group: Inherited'
  cont="$(plan_read_inherit_from "$2")"
  plan_read_inherited "$2" | awk -F'\t' '$1 == "dropped" { d++; next } $1 == "unknown" { u = u "inherited disposal naming none: " $2 "\n"; next }
    $1 != "" { n++ } $1 == "adopted" { a++ } $1 == "again" { c++ } $1 == "closed" { k++ }
    END { printf "inherited: %d\ninherited adopted: %d\ninherited again: %d\ninherited closed: %d\n%s", n, a, c, k, u; if (d) print "debt lines dropped: " d }'
  [ -z "$cont" ] || printf 'inherited from: %s\n' "${cont#"$(plan_read_root "$2")"/}"
}
# What the design's check found, each fact a line: a pass is never called a proof that nothing is built twice.
_reader_design_check() {  # <plan> <spec>
  local rc=0 was="" say
  plan_design_check "$1" "$2" || rc=$?
  [ "$rc" -eq 2 ] || was="$(reader_events "$1" | awk -F'|' -v s="$DESIGN_SUM" "$_READER_AWK"'
    ev() != "opinion" || line_kv("form") != "design" || line_kv("sum") == s { next }
    line_kv("answer") == "object" { id = line_kv("id"); r[id] = line_kv("reason"); ord[++n] = id }
    line_kv("answer") == "kept" { delete r[line_kv("over")] }
    END { for (i = 1; i <= n; i++) if (ord[i] in r) { printf "%s%s", (m++ ? " · " : ""), r[ord[i]] } }')"
  case "$rc:$HELD_ANSWER" in
    0:pass) say='passed; it changed nothing'; [ -z "$was" ] || say='changed; it passes as it stands' ;;
    0:object) say="objects: $HELD_REASON"; [ -z "$HELD_KEPT" ] || say="kept over its objection: $HELD_REASON · why: $HELD_KEPT" ;;
    0:*) say="no answer: $HELD_REASON" ;;
    1:*) say='not asked of the design as it stands' ;;
    *) say='not read' ;;
  esac
  printf 'design check: %s%s\n' "$say" "${was:+ · objected before: $was}"
  [ "$rc" -eq 0 ] || return 0
  [ -z "$HELD_BUILT" ] || printf 'design check says exists: %s\n' "$HELD_BUILT"
  [ -z "$HELD_SEARCHED" ] || printf 'design check searched for: %s\n' "$HELD_SEARCHED"
  printf 'design check took: %s s%s\n' "${HELD_SECS:-0}" "${HELD_COST:+ · \$$HELD_COST}"
}
_reader_facts2() {  # <plan> <spec>
  local k v
  [ -z "$PLAN_DOC_DESIGN" ] || printf 'design: %s\n' "$PLAN_DOC_DESIGN"
  _reader_design_check "$1" "$2"
  printf '%s\n' ${PLAN_DOC_SAY[@]+"${PLAN_DOC_SAY[@]}"} | awk -F'\t' 'NF { if ($1 != g) print "group: " ($1 == "risk" ? "Risks" : toupper(substr($1, 1, 1)) substr($1, 2)); g = $1; print g ": " $2 }'
  _reader_settings "$1" "$_READER_BRANCHES"
  echo 'group: Decisions'
  printf '%s\n' ${PLAN_DOC_ADR[@]+"${PLAN_DOC_ADR[@]}"} "" ${PLAN_DOC_DROW[@]+"${PLAN_DOC_DROW[@]}"} | awk -F'\t' '
    !NF { rows = 1; next }
    !rows { if (!seen[$1, $2]++) rec[$1] = rec[$1] (rec[$1] == "" ? "" : ", ") $2; next }
    { print $1 ": " $2; print $1 " says: " ($4 == "" ? "nothing stated" : $4); print $1 " serves: " $3
      print $1 " record: " (rec[$1] == "" ? "none" : rec[$1]) }'
  echo 'group: Test design'
  printf '%s\n' ${PLAN_DOC_EROW[@]+"${PLAN_DOC_EROW[@]}"} | awk -F'\t' 'NF { r = ($1 == "total") ? "all" : $1; split($3, c, "/")
    if (r != "all") print r " tested by: " ($2 == "" ? "nothing stated" : $2)
    print r " test types: " $4; print r " covered by an existing test: " c[1] " of " c[2] " criteria" }'
  echo 'group: Files'
  for k in requirements design adrs design-ledger; do
    v="$(plan_frontmatter_get "$2" "$k")"; [ -n "$v" ] || v="$(plan_frontmatter_get "$1" "$k")"
    case "$k:$v" in
      requirements:*) printf 'requirements: %s\n' "${v:-not declared}" ;;
      design:?*) printf 'design file: %s\n' "$v" ;;
      design-ledger:?*) printf 'design-ledger: %s\n' "$v" ;;
      adrs:*) { printf '%s\n' ${PLAN_DOC_ADR[@]+"${PLAN_DOC_ADR[@]}"} | cut -f2; printf '%s\n' "$v" | tr -s ' ,' '\n'; } |
        awk '/adr-/ && !seen[$0]++ { print "decision record: " $0; n++ } END { if (!n) print "decision record: none" }' ;;
    esac
  done
}
# A base that is a release holds nothing past it; `release_base` would name the release before.
_reader_lead() {  # <plan> -> the work on its base since the last release
  local r b t d say="not known"
  r="$(plan_read_root "$1")"
  if bionic_need worktree.sh release_base && bionic_need proof.sh proof_plan_base \
     && b="$(git -C "${r:-/}" rev-parse --verify -q "$(proof_plan_base "$1")^{commit}" 2>/dev/null)"; then
    t="$(git -C "$r" tag --points-at "$b")"; say="nothing since tag ${t%%$'\n'*}"
    if [ -z "$t" ]; then
      say="no release before it"; ! release_base "$1" "$r" "$b" || t="$(git -C "$r" tag --points-at "$RB_RELEASE")"
      d="$(git -C "$r" diff --shortstat "$RB_RELEASE" "$b" 2>/dev/null)"
      [ -z "$t" ] || say="tag ${t%%$'\n'*} · commits $(git -C "$r" rev-list --count "$RB_RELEASE..$b")${d:+ ·$d}"
    fi
  fi
  printf 'already on the base: %s\n' "$say"
}
# `fill_gate_width` answers one for a gate it cannot ask, so the gate is asked first.
_reader_room() {  # <plan> <peak>
  bionic_need fill.sh fill_gate_width && [ -n "$(gate_room --plan "$1" 2>/dev/null)" ] || { echo 'room not measured'; return; }
  fill_facts_load "$1"; echo "room for $(fill_gate_width 0 0 "$2") now"
}
_reader_facts3() {  # <plan>
  local p="$1" rows ceil k v id kind say marks rule
  rows="$(units_rows "$1" 2>/dev/null)"
  _reader_settings "$p" "$_READER_BRANCHES"; _reader_lead "$p"
  echo 'group: Tasks'
  # A cell's marks start at its first ` · <word>`, alone or before a colon; the waits are read in the document.
  while IFS=$'\037' read -r id kind say marks && [ -n "$id" ]; do
    v="$(units_kind_role "$kind" "$marks" "$p")"; plan_cut "$say"
    printf '%s: %s\n%s says: %s\n%s done by: %s\n%s marks: %s\n' "$id" "$(plan_task_title "$say")" "$id" "${PLAN_CUT_REST:-nothing stated}" \
      "$id" "${v:-$(units_kind_offer "$kind")}" "$id" "$marks"
  done <<< "$(printf '%s\n' "$rows" | awk -F'\t' '$1 != "" { t = $4; m = ""
    if (match(t, / · [a-z][a-z-]*(: | · |$)/)) { n = split(substr(t, RSTART), w, " · "); t = substr(t, 1, RSTART - 1)
      for (i = 2; i <= n; i++) { if (w[i] ~ /^[a-z][a-z-]*(: |$)/) off = w[i] ~ /^waits-row: /; if (!off) m = m " · " w[i] } }
    printf "%s\037%s\037%s\037step %s · kind %s · %s min · serves %s%s\n", $1, $3, t, $2, $3, $7, $8, m }')"
  echo 'group: Order'
  ceil="$PLAN_DOC_WRITERS"; case "$ceil" in ''|*[!0-9]*|0) ceil="$(printf '%s\n' "$rows" | /usr/bin/grep -c .)" ;; esac
  v="$(units_plan_chain "$1" "$ceil" "$rows" "$(units_edges "$1" 2>/dev/null)")" || printf 'longest chain: not computed: %s\n' "${v#units_width: }"
  k="$(sed -n 's/^width.//p' <<< "$v")"
  printf '%s\n' "$v" | awk -F'\t' -v room="${k:+$(_reader_room "$p" "$k")}" '$1 == "chain" { c = $2; gsub(/,/, ", ", c); print "longest chain: " (c == "" ? "no open task" : c " · " $3 " min") }
    $1 == "total" { print "work in all: " $2 " min" } $1 == "width" { print "peak width: " $2 " · " room } $1 == "mean" { print "mean width: " $2 }'
  echo 'group: Size'
  while read -r k _ rule _; do
    case "$rule" in [-?]) rule='no rule for going over it' ;; *) rule="over by up to $rule lands, listed" ;; esac
    [ "$k" != comment ] || { printf 'size comment: net 0 · %s\n' "$rule"; continue; }
    v="$k-"; set -- $(_plan_task_cells "$p" | plan_size_sum "${v#code-}")
    printf 'size %s: adds %s · removes %s · net %s · %s of %s rows state a size · %s\n' "$k" "$1" "$2" "$(( $1 - $2 ))" "$3" "$4" "$rule"
  done <<< "$(plan_budgets "$p")"
  v="$(plan_size_room "$p")"; printf 'size room: %s\n' "${v%% *}"
  plan_growth "$p"; v="${PLAN_GROWTH_FASTER:+ · tests grow faster: ${PLAN_GROWTH_WHY:-no reason stated}}"
  printf 'tests growth: tests net %s · program net %s%s\n' "$(_plan_signed "$PLAN_GROWTH_TESTS")" "$(_plan_signed "$PLAN_GROWTH_CODE")" "$v"
  echo 'group: Verification'
  v="$(plan_regression_at "$p")"; plan_regression_declared "$p" || v="$v · not declared"
  printf 'matrix rows: %s\nregression: %s\nwalk: %s\n' "$PLAN_DOC_MROWS" "$v" "${PLAN_DOC_WALK:-not declared}"
  rigor_print "$PLAN_DOC_RIGOR" 2>/dev/null || printf 'review rigor: %s\n' "${PLAN_DOC_RIGOR:-not declared}"
  printf 'fix-forecast: %s\n' "$(units_fix_forecast "$p" || echo not stated)"
  _reader_settings "$p" 'Files: spec'
}

# reader_cells <plan> -> per criterion, in order:
# `<criterion>\037<state>\037<by>\037<tier>\037<evidence>\037<auditor>\037<confirmed>\037<serves>`. A standing
# waiver or passing proof naming it discharges it, an untimed proof displacing no timed waiver; an approval fills
# <confirmed> alone, for a person's word proves nothing of what they were shown. auditor: an untimed proof `auditor=`,
# else the newer of its newest verdict from the evidence reviews covering the working head and the result of the newest
# of those that wrote no verdict (pass CONFIRMED, fail REFUTED, flag none). A criterion whose Test cell names a
# section is met, as a proof, by the whole run's log at a proven version that reads its file green while its suite
# holds the section there (lib/proof.sh `proof_suite_met`): nothing is registered for it. A failed proof newer than
# what met it leaves it pending, save over a waiver.
# A criterion a reading refuted, by a REFUTED row or by a cause of it (`refutes=` on the review's proof), stays refuted
# whatever proof or reading is newer, by nothing, its evidence kept (`pending` with none), and its auditor REFUTED: a proof
# is the word of the run that was refuted. It ends one way, a reading after its fix landed (`_reader_causes`), or with the
# person's ruling: a waiver given before it, or after it one that names what it rules (`via=`, `said=`). A failed review
# that names no criterion refutes none: its word is the auditor's alone. 1 for none.
reader_cells() {
  local _rc_plan="$1" _rc_heads _rc_test _rc_facts _rc_suite _rc_out _rc_cause="" _rc_moved="" a
  _rc_test="$(plan_read_criteria "$_rc_plan" 2>/dev/null)" || _rc_test=""
  [ -n "$_rc_test" ] || return 1
  _rc_facts="$(reader_facts "$_rc_plan")" || return
  _rc_heads="$(_reader_covered "$_rc_plan" "$_rc_facts")" || return 2
  # The suite is read only when the fold asks for it: a criterion naming a section still waits beside a whole run's proof.
  _rc_suite=""; case "$_rc_facts" in *kind=regression*) _rc_suite="?" ;; esac
  case "$_rc_facts" in *'|refutes='*|*'|verdict=REFUTED|'*) _rc_cause="$(_reader_causes "$_rc_plan" "$_rc_facts")" || return 2 ;; esac
  # A row counts over a correction of it only in the document as approved, the plan when that holds the rows itself.
  case "$_rc_facts" in *'|ev=place|'*) a=2; ! plan_read_heading "$_rc_plan" "$PLAN_READ_CRITERIA" >/dev/null || a=3
    bionic_need plan.sh plan_step_changed && ! plan_step_changed "$_rc_plan" "$a" && [ -n "$PLAN_STEP_WAS" ] || _rc_moved=1 ;; esac
  _rc_out="$(_reader_cells_fold)" || return
  if [ "$_rc_out" = $'\034need' ]; then
    _rc_suite=""; ! bionic_need proof.sh proof_suite_met || _rc_suite="$(proof_suite_met "$_rc_plan")"
    _rc_out="$(_reader_cells_fold)" || return
  fi
  [ -z "$_rc_out" ] || printf '%s\n' "$_rc_out"
}
# reader_refuted <plan> -> `<criterion> TAB <record>` per criterion that stands refuted, <record> what refuted it.
reader_refuted() { _RC_ASK=1 reader_cells "$1"; }
# reader_places <plan> -> `<criterion> TAB <the design's test> TAB <the corrected one> TAB <how it stands>` per criterion whose
# test is corrected on the record: waiting, confirmed by <record>, approved in the design, or replaced by the design.
reader_places() { _RC_ASK=place reader_cells "$1"; }
# _reader_causes <plan> <facts> -> ` <record>:<criterion>` per criterion a review refuted that no reading has cleared since; 2
# unread. A reading clears it when it stands past the version refuted with code between, holds the landed fix of each cause that
# names it, and, where the review gave it a row, gives it another word or passes the whole. With no cause to name the fix,
# the code between is it.
_reader_causes() {
  local plan tree refs fixed e x hs ys c h y seen=" "
  bionic_need proof.sh proof_refutes && plan="$(proof_run_plan "$1")" && tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)" || return 2
  refs="$(proof_refutes "$plan" "" "$tree" 2>/dev/null)" && fixed="$(proof_fixed "$plan" "$tree")" || return 2
  while IFS=$'\t' read -r e x hs ys c; do
    [ -n "$c" ] || continue
    for y in ${ys//,/ }; do
      case "$seen" in *" $x:$y="*) ;; *)
        git -C "$tree" merge-base --is-ancestor "$x" "$y" 2>/dev/null && { facts_cover "$plan" "$x" "$y" >/dev/null 2>&1; [ $? = 1 ]; }
        seen="$seen$x:$y=$? " ;; esac
      case "$seen" in *" $x:$y=0 "*) ;; *) continue ;; esac
      for h in ${hs//,/ }; do [ "$h" = - ] || git -C "$tree" merge-base --is-ancestor "$h" "$y" 2>/dev/null || continue 2; done
      continue 2
    done
    printf ' %s:%s' "$e" "$c"
  done <<< "$(printf '%s\n\034\n%s\n\034\n%s\n' "$refs" "$fixed" "$2" | awk -F'|' "$_READER_AWK"'
    function refute(c, x, q) { if (!((e, c) in at)) { ord[++n] = e SUBSEP c; Q[e, c] = q }; at[e, c] = x }
    $0 == "\034" { part++; next }
    $0 == "" { next }
    !part { i = index($0, " "); id = e = substr($0, 1, i - 1); sub(/#[0-9]+$/, "", e); ids[e, substr($0, i + 1)] = ids[e, substr($0, i + 1)] " " id; next }
    part == 1 { split($0, b, "\t"); fix[b[1]] = b[3]; next }
    ev() != "proof" { next }
    { k = line_kv("kind"); e = line_kv("evidence"); x = line_kv("head") }
    k == "review" && (q = line_kv("question")) != "" { rq[++r] = q; rh[r] = x; re[r] = e; whole[r] = line_kv("result") == "pass" && line_kv("scope") != "piece"
      for (i = split(line_kv("refutes"), m, ","); i; i--) refute(m[i], x, q) }
    k == "verdict" { said[x, e]; c = line_kv("ac"); if (line_kv("verdict") == "REFUTED") { refute(c, x, "evidence"); row[e, c] } else word[c] = word[c] "," x }
    END { for (i = 1; i <= n; i++) { split(ord[i], m, SUBSEP); e = m[1]; c = m[2]; hs = ys = ""
        for (j = split(ids[e, c], b, " "); j; j--) hs = hs "," (b[j] in fix ? fix[b[j]] : "open")
        if (hs !~ /open/) { ys = (e, c) in row ? word[c] : ""
          for (j = 1; j <= r; j++) if (rq[j] == Q[e, c] && !(re[j] == e && rh[j] == at[e, c]) && (!((e, c) in row) || whole[j] && !((rh[j], re[j]) in said))) ys = ys "," rh[j] }
        print e "\t" at[e, c] "\t" (hs == "" ? "-" : substr(hs, 2)) "\t" (ys == "" ? "-" : substr(ys, 2)) "\t" c } }')"
}
# _reader_covered <plan> <facts> -> the evidence reviews' heads that cover the working branch's (lib/proof.sh `facts_cover`):
# worked out here, so no caller can leave them out. One whose lines precede that head's newest review with no verdict
# decides no cell and is not walked.
_reader_covered() {
  local plan h rv k="" IFS=$' \t\n'
  case "$2" in *'|question=evidence|'*) ;; *) return 0 ;; esac
  bionic_need proof.sh facts_cover || return 2
  plan="$(proof_run_plan "$1")"
  k="${plan%/*}"; [ "$k" != "$plan" ] || k=.
  h="$(proof_branch_head "$plan" "$k")" && [ -n "$h" ] || return 0
  rv="$(printf '%s\n' "$2" | awk -F'|' -v h="$h" "$_READER_AWK"'
    ev() != "proof" { next }
    line_kv("kind") == "review" && line_kv("question") == "evidence" && (x = line_kv("head")) != "" {
      if (!(x in at)) ord[++n] = x; at[x] = NR; r[x, line_kv("evidence")] = NR }
    line_kv("kind") == "verdict" { x = line_kv("head"); said[x, line_kv("evidence")] = 1; vat[x] = NR }
    END { for (k in r) if (index(k, h SUBSEP) == 1 && !(k in said) && r[k] > s) s = r[k]
      for (i = 1; i <= n; i++) { x = ord[i]; if (x == h || at[x] > s || vat[x] > s) print x } }')" || return 2
  [ "$rv" != "$h" ] || { printf '%s' "$h"; return 0; }
  k=""; ! _proof_derive_ready "$plan" || k="$plan"$'\035'"$h"$'\035'"$rv"
  _proof_derive covered "$k" _reader_covered_made "$plan" "$h" $rv
}
_reader_covered_made() {  # <plan> <working head> <review's head>… -> those that cover it
  local plan="$1" h="$2" x hs=""
  shift 2
  for x; do [ "$x" != "$h" ] && ! facts_cover "$plan" "$x" "$h" >/dev/null 2>&1 || hs="${hs:+$hs }$x"; done
  printf '%s' "$hs"
}
_reader_cells_fold() {  # -> reader_cells' rows over its _rc_* inputs; one \034need line when the suite must be read first
  printf 'E\n%s\nM\n%s\nF\n%s\n' "$_rc_test" "$_rc_suite" "$_rc_facts" | awk -F'|' -v hs="$_rc_heads" -v cause="$_rc_cause " -v ask="${_RC_ASK:-}" -v moved="$_rc_moved" "$_READER_AWK$_READER_WHOLE_AWK$(scale_tier_awk)$_PLAN_READ_TEST_AWK"'
    function cell(s, k,   n, i, c) { n = split(s, c, "\t"); for (i = 1; i <= n; i++) if (index(c[i], k "=") == 1) return substr(c[i], length(k) + 2); return "" }
    function held(c) { return (by[c] != "waiver" && lost[c] > met[c]) ? "" : by[c] }
    # refute(c, rk): the review rk refutes c, from the first line that says it.
    function refute(c, rk) { if ((c, rk) in cs) return; cs[c, rk] = NR; cp[c, rk] = (by[c] == "waiver"); if (index(cause, " " rk ":" c " ")) cr[c] = cr[c] "\t" rk }
    function stands(c, at, pre) { return at && !pre && rv[c] < at }
    function same(a, b) { return index(a, b) == 1 && length(a) == length(b) }
    # placed(c): how the correction of the test of c stands, empty for none. It counts once confirmed: by a CONFIRMED verdict
    # that names its test, or by the approved design amended to name it. An amended row is newer than what it replaces.
    function placed(c,   d, own) {
      if (!(c in pn)) return ""
      d = tf[c] " § " tt[c]; own = same(pw[c], pl[c])
      if (own || !moved && !same(d, pw[c])) return !own && same(d, pl[c]) ? "approved in the design" : "replaced by the design"
      return pv[c] == "" ? "waiting" : "confirmed by " pv[c]
    }
    BEGIN { nh = split(hs, hl, " "); for (i = 1; i <= nh; i++) cov[hl[i]] = 1 }
    $0 == "E" || $0 == "M" || $0 == "F" { part = $0; next }
    $0 == "" { next }
    part == "E" { c = cell($0, "criterion"); if (c == "" || (c in seen)) next; seen[c] = 1; ord[++n] = c; tier[c] = tier_of(cell($0, "test-type")); req[c] = cell($0, "requirement")
      if (test_named(cell($0, "test"))) { tf[c] = TN_FILE; tt[c] = TN_TITLE }; next }
    part == "M" && $0 == "?" { probe = 1; next }
    part == "M" { split($0, m, "\t")
      if (m[1] == "V") { sver = m[2]; slog = m[3] } else if (m[1] == "G") green[m[2]] = 1; else if (m[1] == "S") { sec[m[2], m[3]] = 1; sec[m[2], section_key(m[3])] = 1 }
      next }
    { e = ev(); c = (e == "approval") ? line_kv("key") : line_kv("ac") }
    e == "place" { pn[c] = NR; pw[c] = line_kv("was"); pl[c] = line_kv("test"); next }
    e == "proof" && line_kv("kind") == "regression" { whole = 1 }
    whole_result() { ran[line_kv("head")] = NR }
    # A review and its verdicts share a head and a record, the review first. A flag names no criterion it holds back.
    e == "proof" && line_kv("kind") == "review" && (x = line_kv("refutes")) != "" { for (i = split(x, m, ","); i; i--) refute(m[i], line_kv("evidence")) }
    e == "proof" && line_kv("kind") == "review" && line_kv("question") == "evidence" && (line_kv("head") in cov) { r = line_kv("result")
      rk = line_kv("head") SUBSEP line_kv("evidence"); rseq[rk] = NR; rres[rk] = (r == "pass") ? "CONFIRMED" : (r == "flag") ? "" : "REFUTED" }
    e == "proof" && line_kv("kind") == "verdict" { x = line_kv("head"); said[x, line_kv("evidence")] = 1
      if ((c in pn) && line_kv("verdict") == "CONFIRMED" && same(line_kv("test"), pl[c])) pv[c] = line_kv("evidence")
      if (line_kv("verdict") == "REFUTED") refute(c, line_kv("evidence"))
      if (x in cov) { if (c in seen) { vd[c] = line_kv("verdict"); vseq[c] = NR } }; next }
    c == "" || !(c in seen) { next }
    e == "approval" { g = line_kv("by"); gsub(/[^A-Za-z0-9._-]+/, "-", g); sub(/^-+/, "", g); sub(/-+$/, "", g)
      ok[c] = g " " substr(line_kv("at"), 1, 10) " " (line_kv("said") != "" ? line_kv("said") : c) }
    e == "proof" && line_kv("at") == "" && by[c] == "waiver" && at_[c] != "" { next }
    e == "proof" && (line_kv("rc") !~ /^0?$/ || line_kv("result") == "fail") { lost[c] = NR; next }
    e == "waiver" && line_kv("via") line_kv("said") != "" { rv[c] = NR }
    e == "waiver" || e == "proof" {
      by[c] = e; met[c] = NR; ev_[c] = line_kv("evidence"); aud[c] = line_kv("auditor"); at_[c] = line_kv("at") }
    END {
      for (i = 1; i <= n; i++) if ((x = placed(c = ord[i])) != "") {
        if (ask == "place") print c "\t" pw[c] "\t" pl[c] "\t" x; else if (ask == "cell") at[c] = "\037" pl[c] " (" x ")"
        if (x !~ /design$/) { tf[c] = tt[c] = ""; if (x != "waiting" && test_named(pl[c])) { tf[c] = TN_FILE; tt[c] = TN_TITLE } } }
      if (ask == "place") exit
      for (rk in rseq) if (!(rk in said) && rseq[rk] > wseq) { wseq = rseq[rk]; review = rres[rk] }
      if (probe && whole) for (i = 1; i <= n; i++) { c = ord[i]; if (tf[c] != "" && held(c) == "") { print "\034need"; exit } }
      for (i = 1; i <= n; i++) {
        c = ord[i]; b = held(c); f = tf[c]; sub(/.*\//, "", f)
        if (b == "" && slog != "" && (f in green) && ((tf[c], tt[c]) in sec) && ran[sver] + 0 >= lost[c] + 0) {
          b = "proof"; met[c] = ran[sver]; ev_[c] = slog; aud[c] = "" }
        ev1 = (b == "proof" || b == "waiver") ? ev_[c] : ""
        a = (b == "proof" && at_[c] == "") ? aud[c] : ""; old = (a == "REFUTED" && tier[c] != "TM")
        if (a == "") a = (c in vd && vseq[c] > wseq) ? vd[c] : review
        no = ""; for (k = split(cr[c], m, "\t"); k > 1 && no == ""; k--) if (stands(c, cs[c, m[k]], cp[c, m[k]])) no = m[k]
        if (no != "") a = "REFUTED"
        if (ask == 1) { if (no != "") print c "\t" no; continue }
        st = (b == "") ? "pending" : (no != "" || old) ? "refuted" : "discharged"
        print c "\037" st "\037" (st == "refuted" ? "" : b) "\037" tier[c] "\037" ev1 "\037" a "\037" ok[c] "\037" req[c] at[c]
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
# Its callers find the landing library loaded through it.
bionic_need line.sh line_held
