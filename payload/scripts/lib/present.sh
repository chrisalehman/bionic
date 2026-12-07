#!/bin/bash
# payload/scripts/lib/present.sh — a run's facts and answers kept beside the tool's copy of its log, `<copy>.present`,
# behind the seal's wall, so every caller trusts it: fresh while the copy is the kept offset long, the kept edge line
# there and the fold's text its key; grown, the bytes past that edge are folded in; else rebuilt. With no copy it is
# kept in this shell (`-`); PRESENT_STATE names another. Lines: `present/v3|<offset>|<n>`, the edge, the fold's text in
# <n> lines, the step and approvals index in three, then the facts and the answers, each led by its kind.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need reader.sh reader_facts
bionic_need log.sh _log_bytes
bionic_need root.sh bionic_new
bionic_need fields.sh line_value
bionic_need time.sh iso_epoch

PRESENT_IDS="run=log,head,key,tree,landing,request, stop= room="
_PRESENT_ANSWER_AWK='
  function lv(f) { return line_kv(f) }
  function ag(k, f,   l, i) { if (!(k in A) || !(i = index(l = A[k] "|", "|" f "="))) return ""
    l = substr(l, i + length(f) + 2); return substr(l, 1, index(l, "|") - 1) }
  function as(k, f, v,   l, i, j) { if (i = index(l = A[k] "|", "|" f "=")) { j = index(l = substr(l, i + 1), "|")
    A[k] = substr(A[k], 1, i - 1) substr(l, j, length(l) - j) } A[k] = A[k] "|" f "=" v }
  function aa(k, f, v,   o) { as(k, f, (o = ag(k, f)) ? o "," v : v) }
  function ae(k, f,   o) { if ((o = ag(k, f)) ~ /-$/) as(k, f, o U) }
  function am(k) { if (!(k in A)) { A[k] = k; P[k] = ++Q; O[Q] = k } }
  function ad(k, f, v) { if (!index("," ag(k, f) ",", "," v ",")) aa(k, f, v) }
  function rb(k, b,   g, d, f, c, w, x) { if (U < 0) return; g = lv("asked") + 0; d = (lv("reused") == "") * lv("admitted"); if (g && lv("reused") == "") aa(k, "gates", g "-" (d ? d : U))
    if (b || lv("kind") == "regression" || lv("result") !~ /^(green|red|none|discarded|absent)$/ || S == "") { if (b && d) aa(k, "ran", S ":" d "-" U ":b"); return }
    f = substr(lv("result"), 1, 1) (lv("reused") ~ /^[0-9a-f]+$/ ? "u" : ""); c = substr(C, 1, 12) ":" S; x = "," ag(k, "rd") ","
    if (lv("probe") ~ /^[^-]/ || ag(k, "hc") && !index("," ag(k, "oc") ",", "," substr(C, 1, 12) ",")) f = f "p"
    else if (f == "r") ad(k, "rd", c); else if (f == "g" && (w = index(x, "," c ","))) { f = f "t"; x = substr(x, 1, w) substr(x, w + length(c) + 2); as(k, "rd", substr(x, 2, length(x) - 2)) }
    w = (lv("batch") != "" && (x = ag("batch|id=" lv("batch"), "rows")) != "" && x != R) ? x : ""; gsub(",", "+", w)
    x = lv("promised") lv("actual") != "" ? ":" (lv("promised") ~ /^[0-9]+$/ ? lv("promised") : "-") ":" (lv("actual") ~ /^[0-9]+$/ ? lv("actual") : "-") : w != "" ? "::" : ""
    aa(k, d ? "ran" : "vr", S ":" (d ? d : "") "-" U ":" f x (w != "" ? ":" w : "")) }
  function ac(k, l, e,   i, F) { for (i = split(l, F, " "); i; i--) if (!e || lv(F[i]) != "") as(k, F[i], lv(F[i])) }
  function ct(k) { am(k); as(k, "n", ag(k, "n") + 1); as(k, "at", T) }
  function wl(k) { am(k substr($0, index($0, "|"))) }
  function sm(o,   k, w, n, i, j, p, s, t, l) { am(k = "sum|of=" E); n = split(ag(k, "w"), w, ","); s = ag(k, "s") + 0
    for (i = n; i; i--) if (lv("turn") != "" && split(w[i], p, ":") && p[3] == lv("turn")) j = i
    if (!j) as(k, "n", ag(k, "n") + 1); w[j ? j : ++n] = U * 1e6 + (j ? w[j] % 1e6 : ag(k, "n")) ":" o ":" lv("turn")
    for (i = 2; i <= n; i++) for (j = i; j > 1 && w[j] + 0 < w[j - 1] + 0; j--) { o = w[j]; w[j] = w[j - 1]; w[j - 1] = o }
    for (i = 1; i <= n; i++) { split(w[i], p, ":"); j = i < n && p[2] ? int(w[i + 1] / 1e6) - int(p[1] / 1e6) : 0
      if (n - i < 16) { t += j; l = l (l == "" ? "" : ",") w[i] } else s += j }
    as(k, "s", s); as(k, "t", s + t); as(k, "last", int(p[1] / 1e6)); as(k, "on", p[2]); as(k, "w", l) }
  /^\035$/ { M = 1; next }
  !M && ++_h <= sk { next }
  !M && $1 == "run/v1" { XS[++XN] = $0; next }
  !M { X = $1; for (i = 2; i <= ($1 ~ /^(row|debt|count|sum|last|cand|batch|ret|wait)$/ ? 2 : $1 ~ /^(one|use|ask)$/ ? 3 : $1 ~ /^(seen|standing)$/ ? 4 : $1 == "verdict" ? 5 : NF); i++) X = X "|" $i; am(X); A[X] = $0; next }
  { E = lv("ev"); R = lv("row"); T = lv("at"); U = iso2epoch(T); C = lv("commit"); S = lv("suite"); J = 0
    K = "row|row=" R; Y = ag(K, "open"); Z = ag(K, "first"); h = substr($0, length($1 $2) + 2) }
  E == "ready" { am(K); ae(K, "returns"); if (!Z) as(K, "first", T); if (!Y) { as(K, "open", T); ac(K, "cand") }
    ac(K, "stalled bar until sid tree branch debt suites carrier commit name") }
  E == "candidate" && Y { as(K, "cand", C); as(K, "cbase", lv("base")); as(K, "cat", T); ac(K, "stalled") }
  E == "stalled" && Y { as(K, "stalled", T); for (X in A) if (index(X, "seen|row=" R "|") == 1) as(X, "nones", "") }
  E == "check" && Z { X = lv("state"); if (X == "start" && ag(K, "checks") !~ /-$/) aa(K, "checks", U "-"); if (X == "stop") ae(K, "checks") }
  E == "candidate" { am(X = "cand|commit=" C); as(X, "base", lv("base")) }
  E == "verdict" { am(X = "verdict|commit=" C "|suite=" S "|result=" (V = lv("result")) "|row=" R); ac(X, "at tree log"); as(X, "n", ag(X, "n") + 1)
    ct("count|of=verdict"); as(X, "o", ag("count|of=verdict", "n"))
    for (i = split("admitted kind whole", F, " "); i; i--) { as(X, F[i], lv(F[i])); if (!index($0, "|" F[i] "=")) sub("[|]" F[i] "=$", "", A[X]) }
    if (Y) { am(X = "seen|row=" R "|commit=" C "|suite=" S); as(X, "result", V); as(X, "log", L = lv("log")); if (V == "none") aa(X, "nones", L) }
    if (Z) { rb(K)
      as(K, "runs", ag(K, "runs") + 1); if (lv("result") != "absent" && (W = lv("width")) ~ /^[0-9]+$/) as(K, "width", W) } }
  E == "returned" && Y { ae(K, "checks"); aa(K, "returns", U "-"); ac(K, "why log") }
  E == "published" { am("landed" (X = "|row=" R "|commit=" C "|kind=" lv("kind") "|at=" T) ((V = lv("numbers")) == "" ? "" : "|numbers=" V)) }
  E == "published" && Z { ae(K, "checks"); X = "attempt" X
    for (i = split("runs width vr ran gates checks returns first", F, " "); i; i--) { X = X "|" F[i] "=" ag(K, F[i]); as(K, F[i], "") } am(X); as(K, "landed", C) }
  E ~ /^(returned|published)$/ && Y { for (X in A) if (index(X, "seen|row=" R "|") == 1) delete A[X]
    as(K, "open", ""); as(K, "close", E); as(K, "closed", T) }
  E == "batch" { am(X = "batch|id=" lv("id")); as(X, "rows", lv("rows")); if (U >= 0) for (I = split(lv("rows"), N, ","); I; I--)
    if (ag(H = "row|row=" N[I], "first") != "" && ag(H, "checks") !~ /-$/) aa(H, "checks", U "-") }
  E == "drain" && lv("state") == "stop" && U >= 0 { for (X in A) if (index(X, "row|row=") == 1 && ag(X, "checks") ~ /-$/) ae(X, "checks") }
  E == "verdict" && lv("batch") != "" && (X = "batch|id=" lv("batch")) in A { for (I = split(ag(X, "rows"), N, ","); I; I--) if (N[I] != R && ag(H = "row|row=" N[I], "first") != "") rb(H, 1) }
  E == "ready" { if (ag(K, "rd") != "") as(K, "rd", ""); if (C != "") ad(K, "oc", substr(C, 1, 12)) }
  E == "candidate" && (K in A) { ad(K, "oc", substr(C, 1, 12)); as(K, "hc", 1) }
  E == "published" && lv("kind") ~ /^(queue|hand|git)$/ && ag(K, "oc") ag(K, "hc") != "" { as(K, "oc", ""); as(K, "hc", "") }
  E == "proof" && lv("kind") ~ /^(regression|point)$/ { wl("proof") }
  { MF = E ~ /^(ready|verdict|returned|published)$/ && !(E == "published" && lv("kind") ~ /^(record|close)?$/) && !(E == "verdict" && lv("kind") == "regression") \
    && (R == "" || U < 0 || E == "verdict" && (S == "" || lv("result") !~ /^(green|red|none|discarded|absent)$/) || E == "published" && lv("kind") !~ /^(queue|hand|git)$/) }
  MF { ct("count|of=malformed") }
  E ~ /^(standing|stalled)$/ { am("told|" $0) }
  E ~ /^(ready|published|returned)$/ { delete A[X = "ret|row=" R]; if (E == "returned") { am(X); A[X] = X "|" $0 } }
  E == "check" && lv("state") == "waiting" { am(X = "wait|row=" R); A[X] = X "|run/v1|ev=check|state=waiting|row=" R "|on=" lv("on") "|req=" lv("req") }
  E ~ /^(ready|candidate|verdict|returned|published)$/ { delete A["wait|row=" R] }
  E == "standing" { am(X = "standing|head=" lv("head") "|suite=" S "|cause=" lv("cause")); ac(X, "at against log") }
  E == "admitted" { am(X = "debt|id=" lv("id")); ac(X, "at token suite head branch row") }
  E == "void" && (X = "debt|id=" lv("id")) in A { as(X, "void", 1) }
  E == "run" { ct("count|of=run"); aa("count|of=run", "e", U) } E == "hand" && lv("what") == "turn-end-unjudged" { ct("count|of=late") }
  E == "run" && (lv("log") lv("kind") ~ /regression|point/ || lv("answers") lv("point") != "") { wl("run"); J = 1 }
  E == "proof" && lv("kind") == "inherited" { wl("inherited") }
  E == "hand" && lv("what") != "turn-end-unjudged" || E ~ /^(waiver|finding|instruct)$/ || E == "approval" && lv("key") ~ /^standing[.]/ \
    || E == "stop" && lv("state") ~ /^(decline|lift)$/ { wl("act") }
  E ~ /^(stop|room)$/ { am(X = "last|of=" E); A[X] = X h; if (U >= 0) sm(E == "stop" ? lv("idle") != "" : lv("free") + 0 > 0 && lv("waiting") + 0 > 0) }
  (V = lv("by")) ~ /^standing[.]/ && !((X = "use|by=" V "|key=" lv("key")) in A) { am(X); ac(X, "at said") }
  E ~ /^(ruling|dispatch|decision|born|unborn|width)$/ { f = E == "ruling" ? "id" : E == "decision" ? "entry" : E == "width" ? "key" : "row"
    J = !((X = "one|of=" E "|" f "=" lv(f)) in A); am(X); if (E ~ /^(dispatch|decision|unborn)$/) { sub("[|]" f "=[^|]*", "", h); A[X] = X h }
    else for (i = 3; i <= NF; i++) if (ag(X, f = substr($i, 1, index($i, "=") - 1)) == "") { as(X, f, substr($i, length(f) + 2)); J = J || f ~ /^(recorded|pushed|shown)$/ } }
  E == "ask" { if ((V = lv("key")) ~ /^approve:D[0-9]+$/) V = "decide:" substr(V, 9); am(X = "ask|key=" V "|round=" ((V = lv("round")) == "" ? 1 : V))
    if (ag(X, "state") == "") { as(X, "state", "open"); as(X, "sent", "-") } if (ag(X, "opened") == "" && lv("reply") == "") as(X, "opened", T)
    ac(X, "sent title prompt", 1); if (lv("answer") != "") { ac(X, "answer event"); as(X, "answered", T) }
    if ((V = lv("reply")) != "") { as(X, "state", "closed"); as(X, "by", V); as(X, "closed", T) } }
  E == "run" && !J { V = lv("log"); sub(/.*\//, "", V); sub(/[.]log$/, "", V); sub(/-[0-9]+$/, "", V)
    B = ((X = "one|of=run|name=" V) in A) ? substr(A[X], length(X) + 1) : ""; am(X); A[X] = X; ac(X, "request landing tree key head log", 1) }
  w != "" { if (E == "run") XS[++XN] = "run/v1|ev=run|n=" ag("count|of=run", "n") "|at=" T
    if (E == "hand" && lv("what") == "turn-end-unjudged") XS[++XN] = "run/v1|ev=hand|what=turn-end-unjudged|n=" ag("count|of=late", "n") "|at=" T
    else if (E == "run" && !J) { if (B != "") XS[++XN] = "run/v1|ev=cancel|of=run" B; XS[++XN] = $0 }
    else if (J || E !~ /^(born|ruling|run|carry)$/) XS[++XN] = $0 }
  function pa(o,   i, X) { for (i = 1; i <= Q; i++) if ((X = O[i]) in A && P[X] == i) { if (o == "") print A[X]; else print A[X] > o } }
  END { if (w == "") pa() }'
_PRESENT_WRITE_AWK='
  END { rf_ids(ids); for (i = 1; i <= XN; i++) rf(XS[i]); rf_hot(); n = split(ENVIRON["PRESENT_CODE"], F, "\n")
    printf "present/v3|%s|%d\n%s\n%s\n%s\n%s\n|%s\n", off, n, ENVIRON["PRESENT_EDGE"], ENVIRON["PRESENT_CODE"], RF_HS, RF_HG, RF_HK > w
    rf_print(w); pa(w); close(w); printf "%d\n%s\n%s\n|%s\n", n, RF_HS, RF_HG, RF_HK }'
PRESENT_FILE=""; PRESENT_KEY=""; PRESENT_WHOLE=""; PRESENT_LOG=""; _PRESENT_TEXT=""; _PRESENT_SK=0; _PRESENT_FX=""; _PRESENT_FK=""
_PRESENT_IX=""; _PRESENT_CODE=""; _PRESENT_ST=""; _PRESENT_LOGP=""; _PRESENT_HEAD=""; _PRESENT_EDGE=""

# present_at <plan>, present_log <log> -> 0 with the state loaded (_PRESENT_IX, the lines before its facts), PRESENT_KEY
# naming it, PRESENT_FILE its file and PRESENT_WHOLE 1 when it read the log whole; 2 no run's log or a failed fold.
present_at() {
  local log
  PRESENT_KEY="" PRESENT_LOG=""; [ -f "${1:-}" ] && log="$(reader_log "$1")" || return 2
  present_log "$log"
}
present_log() {
  local log="$1" st=- src h="" off="" edge="" new i1="" i2="" i3="|" c=0 n k="" l ld=""
  PRESENT_FILE=""; PRESENT_KEY=""; PRESENT_WHOLE=""; PRESENT_LOG="$log"
  log_mend "$log"; src="$LOG_READ"
  ! _log_copy_place "$log" 2>/dev/null || [ ! -f "$_LC_COPY" ] || { src="$_LC_COPY"; st="${_LC_COPY%.log}.present"; }
  st="${PRESENT_STATE:-$st}"
  [ -n "$_PRESENT_CODE" ] || { h="$(declare -f _present_fold reader_facts)" && [ -n "$h" ] || return 2
    for k in "$READER_IDENTITY" "$PRESENT_IDS" "$_READER_FACTS_AWK" "$_PRESENT_ANSWER_AWK" "$_PRESENT_WRITE_AWK" "$_LINE_FIELDS_AWK" "$_TIME_ISO_AWK"; do
      h="$h${#k}:$k"; done; _PRESENT_CODE="${#h}:$h"; k=""; }
  h=""
  # The state loaded last stands while the file leads with its head and edge.
  if [ "$st" = - ]; then [ "$_PRESENT_ST" != - ] || [ "$_PRESENT_LOGP" != "$log" ] || { h="$_PRESENT_HEAD"; edge="$_PRESENT_EDGE"; ld=1; }
  elif [ -f "$st" ] && { IFS= read -r h; IFS= read -r edge; } < "$st"; then
    if [ "$_PRESENT_ST" = "$st" ] && [ "$_PRESENT_LOGP" = "$log" ] && [ "$h" = "$_PRESENT_HEAD" ] && [ "$edge" = "$_PRESENT_EDGE" ]; then ld=1
    else case "$h" in "present/v3|"*"|"[1-9]*) n="${h##*|}"; case "$n" in *[!0-9]*) ;; *)
      { IFS= read -r h; IFS= read -r edge; IFS= read -r k; while [ "$((n -= 1))" -gt 0 ] && IFS= read -r l; do k="$k"$'\n'"$l"; done
        IFS= read -r i1; IFS= read -r i2; IFS= read -r i3; } < "$st"
      [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$h$edge$k$i1$i2$i3"; printf 'bytes present_load %s\n' $((_LB + 6)); } 2>/dev/null >>"$BIONIC_COUNT" || : ;; esac ;; esac; fi
  fi
  [ -n "$ld" ] || _PRESENT_FK=""
  if [ -n "$ld" ]; then i1="${_PRESENT_IX%%$'\n'*}"; i3="${_PRESENT_IX#*$'\n'}"; i2="${i3%%$'\n'*}"; i3="${i3#*$'\n'}"; fi
  case "$h" in "present/v3|"*) [ -z "$ld" ] && [ "$k" != "$_PRESENT_CODE" ] || { off="${h#present/v3|}"; c="${off#*|}"; off="${off%%|*}"; } ;; esac
  case "$off" in ''|*[!0-9]*) off="" ;; *)
    _log_bytes "$edge"; [ "$off" = 0 ] && h=0 || h=$((_LB + 1)); h=$((off - h))
    if [ -n "$LOG_EDGE_AT" ] && [ "$h" -ge "$LOG_EDGE_AT" ]; then _log_from "$LOG_EDGE_TEXT" $((h - LOG_EDGE_AT)); new="$_LF"
    else new="$(tail -c "+$((h + 1))" "$src" 2>/dev/null; printf x)"; new="${new%x}"; fi
    _log_bytes "$new"; [ -z "${BIONIC_COUNT:-}" ] || printf 'bytes present_at %s\n' "$_LB" 2>/dev/null >>"$BIONIC_COUNT" || :
    [ "$off" = 0 ] || case "$new" in "$edge"$'\n'*) new="${new#"$edge"$'\n'}" ;; *) off="" ;; esac ;;
  esac
  if [ -z "$off" ]; then
    new="$(set -o pipefail; LOG_WHOLE=1 reader_lines "$log" reader_events && printf x)" || return 2
    new="${new%x}"; off=0 i1="" i2="" i3="|" c="" PRESENT_WHOLE=1 _PRESENT_TEXT="" _PRESENT_FK=""
  fi
  case "$new" in *$'\n'|'') ;; *$'\n'*) new="${new%$'\n'*}"$'\n' ;; *) new="" ;; esac
  _PRESENT_IX="$i1"$'\n'"$i2"$'\n'"$i3"
  if [ -z "$new" ] && [ -z "$PRESENT_WHOLE" ]; then
    _PRESENT_ST="$st" _PRESENT_LOGP="$log" _PRESENT_HEAD="present/v3|$off|$c" _PRESENT_EDGE="$edge" _PRESENT_SK=0
    [ -z "$c" ] || _PRESENT_SK=$((c + 5)); PRESENT_KEY="$st $off"; [ "$st" = - ] || [ -z "$c" ] || PRESENT_FILE="$st"; return 0
  fi
  _log_bytes "$new"; off=$((off + _LB)); h="${new%$'\n'}"; h="${h:${#h}>8000?${#h}-8000:0}"
  _PRESENT_ST=""
  _present_fold "$log" "$st" "$off" "${h##*$'\n'}" "$new" "${c:+$((c + 5))}" || return 2
  _PRESENT_ST="$st" _PRESENT_LOGP="$log"; PRESENT_KEY="$st $off"
}

# _present_fold <log> <state or -> <offset> <edge> <new lines> [<lines before the kept facts>] -> them folded in, kept;
# with no count, nothing is kept to fold them onto.
_present_fold() {
  local s="$2" f o=/dev/null
  [ "$s" != - ] || s="${TMPDIR:-/tmp}/bionic-present"
  bionic_new "$s" || return 2
  [ -z "$6" ] || [ "$2" = - ] || o="$2"
  f="$( { [ -z "$6" ] || [ "$2" != - ] || printf '%s' "$_PRESENT_TEXT"; printf '\035\n%s' "$5"; } | PRESENT_CODE="$_PRESENT_CODE" PRESENT_EDGE="$4" \
    awk -F'|' -v w="$BIONIC_NEW" -v off="$3" -v sk="${6:-0}" -v ids="$READER_IDENTITY $PRESENT_IDS" \
    "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_READER_FACTS_AWK$_PRESENT_ANSWER_AWK$_PRESENT_WRITE_AWK" "$o" -)" || { rm -f "$BIONIC_NEW"; return 2; }
  if [ "$2" = - ]; then _PRESENT_TEXT="$(<"$BIONIC_NEW")"$'\n'; rm -f "$BIONIC_NEW"
  else mv -f "$BIONIC_NEW" "$2" || { rm -f "$BIONIC_NEW"; return 2; }; PRESENT_FILE="$2"; fi
  _PRESENT_IX="${f#*$'\n'}" _PRESENT_HEAD="present/v3|$3|${f%%$'\n'*}" _PRESENT_EDGE="$4" _PRESENT_SK=$((${f%%$'\n'*} + 5)) _PRESENT_FK=""
}

# present_read [awk options] <program> -> it over the answers loaded last, else the log's fold; 2 unread
present_read() {
  local IFS=$' \t\n' p
  p="$_LINE_FIELDS_AWK"'!_ps { if (++_pi <= _pk || $1 == "run/v1") { NR = 0; next } _ps = 1 } _pb != "" { _pn += length($0) + 1 }
    END { if (_pb != "") printf "bytes present_read %d\n", _pn >> _pb }'"${!#}"
  if [ -z "$PRESENT_KEY" ]; then
    [ -f "$PRESENT_LOG" ] || return 2
    { printf '\035\n'; LOG_WHOLE=1 reader_lines "$PRESENT_LOG" reader_events; } | awk -F'|' "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_ANSWER_AWK" |
      awk -F'|' -v _pk=0 -v _pb="${BIONIC_COUNT:-}" "${@:1:$#-1}" "$p"
  elif [ -n "$PRESENT_FILE" ]; then awk -F'|' -v _pk="$_PRESENT_SK" -v _pb="${BIONIC_COUNT:-}" "${@:1:$#-1}" "$p" "$PRESENT_FILE"
  else printf '%s' "$_PRESENT_TEXT" | awk -F'|' -v _pk="$_PRESENT_SK" -v _pb="${BIONIC_COUNT:-}" "${@:1:$#-1}" "$p"; fi
}

present_facts() {
  [ -z "${1:-}" ] || present_at "$1" || return 2
  if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PRESENT_IX"; else _present_facts; printf '%s' "$_PRESENT_FX"; fi
}
# _present_facts -> _PRESENT_FX, the facts of the state loaded last, read once a state
_present_facts() {
  [ "$_PRESENT_FK" != "$PRESENT_KEY" ] || return 0
  _PRESENT_FX="$(_present_lines run/v1; printf x)"; _PRESENT_FX="${_PRESENT_FX%x}"; _PRESENT_FK="$PRESENT_KEY"
  [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$_PRESENT_FX"; printf 'bytes present_load %s\n' "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
}
# _present_lines <kind> [all [<as>]] -> the kept lines of a kind, the facts that lead or with `all` any, led by <as>
_present_lines() {
  [ -n "$PRESENT_KEY" ] || return 0
  if [ -n "$PRESENT_FILE" ]; then _present_scan "$@" < "$PRESENT_FILE"; else _present_scan "$@" <<< "$_PRESENT_TEXT"; fi
}
_present_scan() {
  local n="$_PRESENT_SK" l
  while [ "$n" -gt 0 ] && IFS= read -r l; do n=$((n - 1)); done
  while IFS= read -r l; do case "$l" in ("$1|"*) printf '%s%s\n' "${3:-$1}" "${l#"$1"}" ;; (*) [ -n "${2:-}" ] || break ;; esac; done
}

present_ask() {
  local plan="${1:-}"; shift
  present_at "$plan" || return 2
  present_answer "$@"
}
# present_answer <function> [args] -> present_ask's answer over the state loaded last
present_answer() {
  local f
  case "$1" in
    reader_q_step) _reader_hot_take "$_PRESENT_IX"; reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
    reader_q_approved) _reader_hot_take "$_PRESENT_IX"; reader_v_approved "$2" "${3:-}"; return ;;
  esac
  declare -F _present_rounds >/dev/null || { f="$(declare -f reader_ask_rounds)"; eval "_present_rounds${f#reader_ask_rounds}"; }
  ( reader_facts() { present_facts "" "${2:-}"; }
    reader_ask_rounds() { present_rounds "$@"; }
    "$@" )
}
present_rounds() {
  [ "${1:-}" != - ] || { _present_rounds -; return; }
  present_read "$_READER_ASK_AWK"'$1 == "ask" { ask_line(line_kv("key"), line_kv("round"), line_kv("state"), line_kv("sent"), line_kv("opened"), line_kv("title"),
    line_kv("prompt"), line_kv("by"), line_kv("closed"), line_kv("answer"), line_kv("answered"), line_kv("event")) }'
}
