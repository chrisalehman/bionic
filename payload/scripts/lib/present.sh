#!/bin/bash
# payload/scripts/lib/present.sh — a run's facts, landing lines and answers kept beside the tool's copy of its log,
# `<copy>.present`, behind the seal's wall, so every caller trusts it: fresh while the copy is the kept offset long, the
# kept edge line there and the fold's text its key; grown, the bytes past that edge are folded in; else rebuilt. With no
# copy it is kept in this shell (`-`); PRESENT_STATE names another.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need reader.sh reader_facts
bionic_need log.sh _log_bytes
bionic_need root.sh bionic_new
bionic_need fields.sh line_value
bionic_need time.sh iso_epoch

PRESENT_IDS="run=log,head,key,tree,landing,request, stop= room="
PRESENT_LANDING="ready candidate verdict returned published stalled standing drain hand settled admitted void batch walk run proof waiver finding stop room carry check"
_PRESENT_LAND_AWK='
  function set(r, a) { if (!(r in at)) { at[r] = a; o[sq[r] = ++q] = r } }
  function clr(r) { if (r in at) { delete o[sq[r]]; delete at[r]; delete sq[r] } }
  BEGIN { n = split(t, w, " "); for (i = 1; i <= n; i++) keep[w[i]] = 1
    n = split(c, w, "|"); for (i = 1; i <= n; i++) { j = index(w[i], " "); set(substr(w[i], j + 1), substr(w[i], 1, j - 1)) } }
  { e = line_kv("ev") } !(e in keep) { next }
  { r = line_kv("row"); a = line_kv("at") }
  e == "carry" && (r in at) && a >= at[r] { next }
  (e == "carry" || e == "candidate") && iso2epoch(a) >= 0 { set(r, a) }
  e == "batch" { n = split(line_kv("rows"), w, ","); for (i = 1; i <= n; i++) clr(w[i]) }
  e == "returned" || e == "published" { clr(r) }
  { print }
  END { for (i = 1; i <= q; i++) if (i in o) s = s (s == "" ? "" : "|") at[o[i]] " " o[i]; printf "\036%s", s }'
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
  !M { X = $1; for (i = 2; i <= ($1 ~ /^(row|settled|debt|count|sum|last|cand|batch|ret|wait)$/ ? 2 : $1 ~ /^(one|use|ask)$/ ? 3 : $1 ~ /^(seen|standing)$/ ? 4 : $1 == "verdict" ? 5 : NF); i++) X = X "|" $i; am(X); A[X] = $0; next }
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
  E == "settled" { for (i = split(lv("findings") "," lv("cells"), F, ","); i; i--) if (F[i] != "") { am(X = "settled|id=" F[i]); ac(X, "at commit row") } }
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
  fs != "" { if (E == "run") print "run/v1|ev=run|n=" ag("count|of=run", "n") "|at=" T > fs
    if (E == "hand" && lv("what") == "turn-end-unjudged") print "run/v1|ev=hand|what=turn-end-unjudged|n=" ag("count|of=late", "n") "|at=" T > fs
    else if (E == "run" && !J) { if (B != "") print "run/v1|ev=cancel|of=run" B > fs; print > fs }
    else if (J || E !~ /^(born|ruling|run|carry)$/) print > fs }
  END { printf pa; for (i = 1; i <= Q; i++) if ((X = O[i]) in A && P[X] == i) print A[X] }'
PRESENT_FILE=""; PRESENT_FACTS=""; PRESENT_ASKS=""; PRESENT_FINDINGS=""; PRESENT_INHERITED=""; PRESENT_STANDING=""; PRESENT_KEY=""; PRESENT_WHOLE=""
PRESENT_ANSWERS=""; PRESENT_LOG=""
PRESENT_LINES=""; _PRESENT_CARRY=""; _PRESENT_IX=""; _PRESENT_CODE=""; _PRESENT_ST=""; _PRESENT_LOGP=""; _PRESENT_HEAD=""; _PRESENT_EDGE=""

# present_at <plan>, present_log <log> -> 0 with the state loaded (PRESENT_*, _PRESENT_IX), PRESENT_KEY naming it,
# PRESENT_FILE its file and PRESENT_WHOLE 1 when it read the log whole; 2 no run's log or a failed fold.
present_at() {
  local log
  PRESENT_KEY="" PRESENT_LOG=""; [ -f "${1:-}" ] && log="$(reader_log "$1")" || return 2
  present_log "$log"
}
present_log() {
  local log="$1" st=- src h="" off="" edge="" new i1="" i2="" i3="|" a="" fi="" in="" f="" ld="" c="" ln="" k="" sd="" an=""
  PRESENT_FILE=""; PRESENT_KEY=""; PRESENT_WHOLE=""; PRESENT_LOG="$log"
  log_mend "$log"; src="$LOG_READ"
  ! _log_copy_place "$log" 2>/dev/null || [ ! -f "$_LC_COPY" ] || { src="$_LC_COPY"; st="${_LC_COPY%.log}.present"; }
  st="${PRESENT_STATE:-$st}"
  [ -n "$_PRESENT_CODE" ] || { h="$(declare -f _present_fold reader_facts)" && [ -n "$h" ] || return 2
    for k in "$READER_IDENTITY" "$PRESENT_IDS" "$PRESENT_LANDING" "$_PRESENT_LAND_AWK" "$_PRESENT_ANSWER_AWK" "$_LINE_FIELDS_AWK" "$_TIME_ISO_AWK"; do
      h="$h${#k}:$k"; done; _PRESENT_CODE="${#h}:$h"; k=""; }
  h=""
  # The state loaded last stands while the file leads with its head and edge.
  if [ "$st" = - ]; then [ "$_PRESENT_ST" != - ] || [ "$_PRESENT_LOGP" != "$log" ] || { h="$_PRESENT_HEAD"; edge="$_PRESENT_EDGE"; ld=1; }
  elif [ -f "$st" ] && { IFS= read -r h; IFS= read -r edge; } < "$st"; then
    if [ "$_PRESENT_ST" = "$st" ] && [ "$_PRESENT_LOGP" = "$log" ] && [ "$h" = "$_PRESENT_HEAD" ] && [ "$edge" = "$_PRESENT_EDGE" ]; then ld=1
    else case "$h" in "present/v2|"*"|${#_PRESENT_CODE}") { IFS= read -r h; IFS= read -r edge; IFS= read -r -d '' k; IFS= read -r i1; IFS= read -r i2; IFS= read -r i3
      IFS= read -r -d $'\036' a; IFS= read -r _; IFS= read -r -d $'\036' fi; IFS= read -r _
      IFS= read -r -d $'\036' in; IFS= read -r _; IFS= read -r -d $'\036' sd; IFS= read -r _; IFS= read -r c; IFS= read -r -d $'\036' ln; IFS= read -r _
      IFS= read -r -d $'\036' an; IFS= read -r _; IFS= read -r -d '' f || :; } < "$st"
      [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$h$edge$k$i1$i2$i3$a$fi$in$sd$c$ln$an$f"; printf 'bytes present_load %s\n' $((_LB + 19)); } 2>/dev/null >>"$BIONIC_COUNT" || : ;; esac; fi
  fi
  if [ -n "$ld" ]; then f="$PRESENT_FACTS" a="$PRESENT_ASKS" fi="$PRESENT_FINDINGS" in="$PRESENT_INHERITED" sd="$PRESENT_STANDING" c="$_PRESENT_CARRY" ln="$PRESENT_LINES" an="$PRESENT_ANSWERS"
    i1="${_PRESENT_IX%%$'\n'*}"; i3="${_PRESENT_IX#*$'\n'}"; i2="${i3%%$'\n'*}"; i3="${i3#*$'\n'}"; fi
  case "$h" in "present/v2|"*"|${#_PRESENT_CODE}") [ -z "$ld" ] && [ "$k" != "$_PRESENT_CODE" ] || { off="${h#present/v2|}"; off="${off%%|*}"; } ;; esac
  case "$off" in ''|*[!0-9]*) off="" ;; *)
    _log_bytes "$edge"; [ "$off" = 0 ] && h=0 || h=$((_LB + 1)); h=$((off - h))
    if [ -n "$LOG_EDGE_AT" ] && [ "$h" -ge "$LOG_EDGE_AT" ]; then _log_from "$LOG_EDGE_TEXT" $((h - LOG_EDGE_AT)); new="$_LF"
    else new="$(tail -c "+$((h + 1))" "$src" 2>/dev/null; printf x)"; new="${new%x}"; fi
    _log_bytes "$new"; [ -z "${BIONIC_COUNT:-}" ] || printf 'bytes present_at %s\n' "$_LB" 2>/dev/null >>"$BIONIC_COUNT" || :
    [ "$off" = 0 ] || case "$new" in "$edge"$'\n'*) new="${new#"$edge"$'\n'}" ;; *) off="" ;; esac ;;
  esac
  if [ -z "$off" ]; then
    new="$(set -o pipefail; LOG_WHOLE=1 reader_lines "$log" reader_events && printf x)" || return 2
    new="${new%x}"; off=0 i1="" i2="" i3="|" a="" fi="" in="" sd="" f="" c="" ln="" an="" PRESENT_WHOLE=1
  fi
  case "$new" in *$'\n'|'') ;; *$'\n'*) new="${new%$'\n'*}"$'\n' ;; *) new="" ;; esac
  PRESENT_FACTS="$f"; PRESENT_ASKS="$a"; PRESENT_FINDINGS="$fi"; PRESENT_INHERITED="$in"; PRESENT_STANDING="$sd"; _PRESENT_IX="$i1"$'\n'"$i2"$'\n'"$i3"
  PRESENT_LINES="$ln"; _PRESENT_CARRY="$c"; PRESENT_ANSWERS="$an"
  if [ -z "$new" ]; then
    _PRESENT_ST="$st" _PRESENT_LOGP="$log" _PRESENT_HEAD="present/v2|$off|${#_PRESENT_CODE}" _PRESENT_EDGE="$edge"
    PRESENT_KEY="$st $off"; [ "$st" = - ] || PRESENT_FILE="$st"; return 0
  fi
  _log_bytes "$new"; off=$((off + _LB)); h="${new%$'\n'}"; h="${h:${#h}>8000?${#h}-8000:0}"
  _PRESENT_ST=""
  _present_fold "$log" "$st" "present/v2|$off|${#_PRESENT_CODE}" "${h##*$'\n'}" "$new" || return 2
  _PRESENT_ST="$st" _PRESENT_LOGP="$log"; PRESENT_KEY="$st $off"
}

# Cut in bytes: under a multibyte locale each suffix match step rereads the rest.
_present_cut() {
  local LC_ALL=C
  l="${f%$'\036'*}"; _PRESENT_CARRY="${f:$((${#l} + 1))}"; f="${l%$'\036'*}"; PRESENT_ANSWERS="${l:$((${#f} + 1))}"
}
# _present_fold <log> <state or -> <head> <edge> <new lines> -> them folded in, kept.
_present_fold() {
  local a="$PRESENT_ASKS" fi="$PRESENT_FINDINGS" in="$PRESENT_INHERITED" sd="$PRESENT_STANDING" kf="$PRESENT_FACTS" nw="$5" f ix="" f2 f3 l s="$2"
  case "$5" in *'|ev=ask'*|*'|ev=finding|'*|*'|ev=proof|kind=inherited|'*|*'|key=standing.'*|*'|by=standing.'*)
    f="$(printf '%s' "$5" | awk -F'|' '/\|ev=ask(\||$)/ { print "a" $0 } $2 == "ev=finding" && NF > 2 { print "f" $0 }
      $2 == "ev=proof" && $3 == "kind=inherited" && NF > 3 { print "i" $0 }
      index($0, "|key=standing.") || index($0, "|by=standing.") { print "s" $0 }')" || return 2
    while IFS= read -r l; do case "$l" in a*) a="$a${l#a}"$'\n' ;; f*) fi="$fi${l#f}"$'\n' ;; i*) in="$in${l#i}"$'\n' ;; s*) sd="$sd${l#s}"$'\n' ;; esac; done <<< "$f" ;;
  esac
  [ "$s" != - ] || s="${TMPDIR:-/tmp}/bionic-present"
  bionic_new "$s" || { PRESENT_FACTS="" PRESENT_ANSWERS=""; return 2; }
  f="$(printf '%s\035\n%s' "$PRESENT_ANSWERS" "$5" | awk -F'|' -v t="$PRESENT_LANDING" -v c="$_PRESENT_CARRY" -v pa=$'\036' -v fs="$BIONIC_NEW.in" \
    "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_ANSWER_AWK$_PRESENT_LAND_AWK" && printf x)" || { rm -f "$BIONIC_NEW" "$BIONIC_NEW.in"; return 2; }
  f="${f%x}"; _present_cut; PRESENT_LINES="$PRESENT_LINES$f"
  f="$( set -o pipefail; reader_events() { printf '%s' "$kf"; [ ! -s "$BIONIC_NEW.in" ] || printf '%s\n' "$(<"$BIONIC_NEW.in")"; }
    READER_IDENTITY="$READER_IDENTITY $PRESENT_IDS" reader_facts "$1" "$BIONIC_NEW.hot" k && printf x )" || { rm -f "$BIONIC_NEW" "$BIONIC_NEW.hot" "$BIONIC_NEW.in"; return 2; }
  { read -r _; IFS= read -r ix; IFS= read -r f2; IFS= read -r f3; } < "$BIONIC_NEW.hot"
  PRESENT_FACTS="${f%x}"; PRESENT_ASKS="$a"; PRESENT_FINDINGS="$fi"; PRESENT_INHERITED="$in"; PRESENT_STANDING="$sd"; _PRESENT_IX="$ix"$'\n'"$f2"$'\n'"$f3"
  _PRESENT_HEAD="$3" _PRESENT_EDGE="$4"
  if [ "$2" != - ]; then
    printf '%s\n%s\n%s\000%s\n%s\n%s\036\n%s\036\n%s\036\n%s\036\n%s\n%s\036\n%s\036\n%s' "$3" "$4" "$_PRESENT_CODE" "$ix" "$f2"$'\n'"$f3" "$a" "$fi" "$in" "$sd" "$_PRESENT_CARRY" \
      "$PRESENT_LINES" "$PRESENT_ANSWERS" "$PRESENT_FACTS" > "$BIONIC_NEW" \
      && mv -f "$BIONIC_NEW" "$2" && PRESENT_FILE="$2"
  fi
  rm -f "$BIONIC_NEW" "$BIONIC_NEW.hot" "$BIONIC_NEW.in"
}

# present_read [awk options] <program> -> it over the answers loaded last, else the log's fold; 2 unread
present_read() {
  local a="$PRESENT_ANSWERS" IFS=$' \t\n'
  [ -n "$PRESENT_KEY" ] || { [ -f "$PRESENT_LOG" ] && a="$( { printf '\035\n'; LOG_WHOLE=1 reader_lines "$PRESENT_LOG" reader_events; } |
    awk -F'|' "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_ANSWER_AWK")"; } || return 2
  _log_bytes "$a"; [ -z "${BIONIC_COUNT:-}" ] || printf 'bytes present_read %s\n' "$_LB" 2>/dev/null >>"$BIONIC_COUNT" || :
  printf '%s' "$a" | awk -F'|' "${@:1:$#-1}" "$_LINE_FIELDS_AWK${!#}"
}

present_facts() {
  [ -z "${1:-}" ] || present_at "$1" || return 2
  if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PRESENT_IX"; else printf '%s' "$PRESENT_FACTS"; fi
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
