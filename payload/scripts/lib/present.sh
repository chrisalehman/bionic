#!/bin/bash
# payload/scripts/lib/present.sh — a run's answers kept beside its log in the home, behind the seal's wall: `<copy>.present`
# and the stored state and lists, each folded forward past its offset and edge, else rebuilt; with no home, in this shell.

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
  E == "ready" { am(K); ae(K, "returns"); if (!Z) as(K, "first", T); if (!Y) { as(K, "open", T); ac(K, "cand"); as(K, "suites", "") }
    ac(K, "stalled bar until sid tree branch debt carrier commit name") }
  E == "candidate" && Y { as(K, "cand", C); as(K, "cbase", lv("base")); as(K, "cat", T); ac(K, "stalled suites") }
  E == "stalled" && Y { as(K, "stalled", T); for (X in A) if (index(X, "seen|row=" R "|") == 1) as(X, "nones", "") }
  E == "check" && Z { X = lv("state"); if (X == "start" && ag(K, "checks") !~ /-$/) aa(K, "checks", U "-"); if (X == "stop") ae(K, "checks") }
  E == "candidate" { am(X = "cand|commit=" C); as(X, "base", lv("base")) }
  E == "verdict" { am(X = "verdict|commit=" C "|suite=" S "|result=" (V = lv("result")) "|row=" R); ac(X, "at tree log"); as(X, "n", ag(X, "n") + 1)
    ct("count|of=verdict"); as(X, "o", ag("count|of=verdict", "n"))
    for (i = split("admitted kind whole promised actual", F, " "); i; i--) { as(X, F[i], lv(F[i])); if (!index($0, "|" F[i] "=")) sub("[|]" F[i] "=$", "", A[X]) }
    if (Y) { am(X = "seen|row=" R "|commit=" C "|suite=" S); as(X, "result", V); as(X, "log", L = lv("log")); if (V == "none") aa(X, "nones", L) }
    if (Z) { rb(K)
      as(K, "runs", ag(K, "runs") + 1); if (lv("result") != "absent" && (W = lv("width")) ~ /^[0-9]+$/) as(K, "width", W) } }
  E == "returned" && Y { ae(K, "checks"); aa(K, "returns", U "-"); ac(K, "why log") }
  E == "published" { am("landed" (X = "|row=" R "|commit=" C "|kind=" lv("kind") "|at=" T) ((V = lv("numbers")) == "" ? "" : "|numbers=" V) ((V = lv("suites")) == "" ? "" : "|suites=" V)) }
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
# _PRESENT_MF_AWK: MF, the line is a landing event short of a field its readers need; both folds count it
_PRESENT_MF_AWK='
  { _e = line_kv("ev"); _k = line_kv("kind"); MF = _e ~ /^(ready|verdict|returned|published)$/ && !(_e == "published" && _k ~ /^(record|close)?$/) && !(_e == "verdict" && _k == "regression") \
    && (line_kv("row") == "" || iso2epoch(line_kv("at")) < 0 || _e == "verdict" && (line_kv("suite") == "" || line_kv("result") !~ /^(green|red|none|discarded|absent)$/) || _e == "published" && _k !~ /^(queue|hand|git)$/) }'
# PRESENT_FOLD names the stored state and lists: the cksum of the program handed to awk.
_PRESENT_STATE_AWK='
  function vf(f) { return line_kv(f) }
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
  function sinh(s,   X, b) { for (X in SA) if (index(X, "inherited|") == 1) { b = sg(X, "suite"); sub(/.*\//, "", b); if (b == s) return 1 } return 0 }
  function skey(l,   n, p, k, i, m) { n = split(l, p, "|"); m = p[1] in KF ? KF[p[1]] : n
    if (p[1] == "one" && p[2] == "of=held" || p[1] == "debt" && p[2] ~ /^concept=/) m = 3; k = p[1]; for (i = 2; i <= m; i++) k = k "|" p[i]; return k }
  function sdel(p,   X) { for (X in SA) if (index(X, p) == 1) delete SA[X] }
  function sw(k, p,   i) { SA[k] = k; for (i = 3; i <= NF; i++) if ($i !~ p) SA[k] = SA[k] "|" $i }
  function srw(k, p, l,   n, i, F, V) { n = split(l, F, " "); for (i = 1; i <= n; i++) V[i] = sg(k, F[i]); sw(k, p); for (i = 1; i <= n; i++) if (V[i] != "") ss(k, F[i], V[i]) }
  function stk(r, f, v, a,   k) { if (r == "") return; k = "task|row=" r; if (a) { sn(k); sd(k, f, v) } else if (k in SA) ss(k, f, sdr(sg(k, f), v)) }
  function srb(k, b,   g, d, f, c, w, x, n, i, P) { if (sU < 0) return; g = vf("asked") + 0; d = (vf("reused") == "") * vf("admitted")
    if (g && vf("reused") == "") sx(k, "gates", g "-" (d ? d : sU))
    if (b || vf("kind") == "regression" || vf("result") !~ /^(green|red|none|discarded|absent)$/ || sS == "") { if (b && d) sx(k, "ran", sS ":" d "-" sU ":b"); return }
    f = substr(vf("result"), 1, 1) (vf("reused") ~ /^[0-9a-f]+$/ ? "u" : ""); c = substr(sC, 1, 12) ":" sS; x = "," sg(k, "rd") ","
    if (vf("probe") ~ /^[^-]/ || sg(k, "hc") && !index("," sg(k, "oc") ",", "," substr(sC, 1, 12) ",")) f = f "p"
    else if (f == "r") { n = ""; for (i = split(sg(k, "rd"), P, ","); i; i--) if (index(P[i], substr(sC, 1, 12) ":") == 1) n = P[i] (n == "" ? "" : "," n); ss(k, "rd", n); sd(k, "rd", c) }
    else if (f == "g" && (w = index(x, "," c ","))) { f = f "t"; x = substr(x, 1, w) substr(x, w + length(c) + 2); ss(k, "rd", substr(x, 2, length(x) - 2)) }
    w = (vf("batch") != "" && (x = sg("batch|id=" vf("batch"), "rows")) != "" && x != sR) ? x : ""; gsub(",", "+", w)
    x = vf("promised") vf("actual") != "" ? ":" (vf("promised") ~ /^[0-9]+$/ ? vf("promised") : "-") ":" (vf("actual") ~ /^[0-9]+$/ ? vf("actual") : "-") : w != "" ? "::" : ""
    sx(k, d ? "ran" : "vr", sS ":" (d ? d : "") "-" sU ":" f x (w != "" ? ":" w : "")); if (d) { sn(x = "iv|row=" sR); sx(x, "runs", sS ":" d "-" sU ":" w) }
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
  function sland(k,   K, i, j, x, P, a, b, n, h, X, Y, R, hb, m, nh, HM, HO, RA, RB, RW, RN, HX, nro, GA, GB, ng, y) {
    K = vf("kind"); split("", IN); split("", nI); nr = 0; sv = ""; nb = 0; ng = 0
    W1 = sU; W0 = sZ != "" ? iso2epoch(sZ) : -1
    siv(1, sg(k, "returns")); siv(3, sg(k, "checks")); siv(7, sg(k, "gates")); sruns(sg(k, "ran")); sruns(sg(k, "vr"))
    P[1] = P[2] = P[3] = P[4] = 0; m = "-"
    if (K == "queue" && W0 >= 0) { BB[++nb] = W0; BB[++nb] = W1; m = sprintf("%.1f", (W1 - W0) / 60)
      for (x = 1; x <= 7; x += 2) for (i = 1; i <= IN[x]; i++) sput(x, IA[x, i], IB[x, i])
      for (i = 2; i <= nb; i++) { y = BB[i]; for (j = i - 1; j >= 1 && BB[j] > y; j--) BB[j + 1] = BB[j]; BB[j + 1] = y }
      for (i = 1; i < nb; i++) if (BB[i + 1] > BB[i]) { x = (BB[i] + BB[i + 1]) / 2
        j = sheld(1, x) ? 1 : !sheld(3, x) ? 4 : (sheld(7, x) && !sheld(5, x)) ? 2 : 3; P[j] += BB[i + 1] - BB[i]
        if (j == 2) { GA[++ng] = BB[i]; GB[ng] = BB[i + 1] } }
      for (X in SA) if (index(X, "iv|row=") == 1) { h = substr(X, 8); n = split(sg(X, "runs"), R, ",")
        for (i = 1; i <= n; i++) { split(R[i], y, ":"); a = substr(y[2], 1, index(y[2], "-") - 1); b = substr(y[2], index(y[2], "-") + 1)
          for (j = ++nro; j > 1 && RB[HX[j - 1]] > b + 0; j--) HX[j] = HX[j - 1]; HX[j] = nro
          RA[nro] = a + 0; RB[nro] = b + 0; RN[nro] = h "/" y[1]; Y = y[3]; gsub(/[+]/, ",", Y); RW[nro] = Y == "" ? h : Y } }
      for (i = 1; i <= ng; i++) for (j = 1; j <= nro; j++) if (!index("," RW[h = HX[j]] ",", "," sR ",")) {
        a = RA[h] > GA[i] ? RA[h] : GA[i]; b = RB[h] < GB[i] ? RB[h] : GB[i]
        if (b > a) { if (!(RN[h] in HM)) HO[++nh] = RN[h]; HM[RN[h]] += b - a } }
      for (i = 1; i <= nh; i++) hb = hb (i > 1 ? "," : "") sprintf("%s:%.1fm", HO[i], HM[HO[i]] / 60) }
    ss(k, "l_commit", sC); ss(k, "l_kind", K); ss(k, "l_at", sT); ss(k, "l_min", K == "queue" && W0 >= 0 ? W1 - W0 : "")
    ss(k, "l_parts", m == "-" ? "" : P[4] ":" P[2] ":" P[3] ":" P[1]); ss(k, "l_runs", nr); ss(k, "l_width", m != "-" && sg(k, "width") ~ /^[0-9]+$/ ? sg(k, "width") : "")
    ss(k, "l_held", hb == "" ? "-" : hb)
    sn(X = "\001landing|row=" sR "|kind=" K "|ready=" (m == "-" ? "-" : sZ) "|landed=" sT)
    SA[X] = X "|minutes=" m "|runs=" nr "|queued=" (m == "-" ? "-" : sprintf("%.1f", P[4] / 60)) "|gate=" (m == "-" ? "-" : sprintf("%.1f", P[2] / 60)) \
      "|suites=" (m == "-" ? "-" : sprintf("%.1f", P[3] / 60)) "|rework=" (m == "-" ? "-" : sprintf("%.1f", P[1] / 60)) "|width=" sg(k, "l_width") "|held-by=" (hb == "" ? "-" : hb) sv }
  function sf(   X, V, W, N, i, n, F, o, H, R, Y, j, M) {
    if ($1 != "run/v1") return
    sE = vf("ev"); sR = vf("row"); sT = vf("at"); sU = iso2epoch(sT); sC = vf("commit"); sS = vf("suite")
    sK = "row|row=" sR; sY = sg(sK, "open"); sZ = sg(sK, "first"); sh = substr($0, length($1 $2) + 3)
    if (sU >= 0 && (sE == "verdict" && vf("kind") != "regression" || sE == "ready" && sZ == "") && (sg("run", "t0") == "" || sU < sg("run", "t0") + 0)) ss("run", "t0", sU)
    if (sE == "step") ss("run", "step", vf("n"))
    else if (sE == "abandon") ss("run", "gone", 1)
    else if (sE == "approval" && (V = vf("key")) ~ /^standing[.]/) { X = "rule|key=" V; if (vf("lifted") != "") delete SA[X]; else { sn(X); sc(X, "scope at said"); if (sg(X, "uses") == "") ss(X, "uses", 0) } }
    else if (sE == "approval" && V != "") { sd("run", "approved", V); if (V == "step3") ss("run", "step3", sU); sn(X = "approval|key=" V); sw(X, "^key=") }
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
      if (V == "green" && (vf("admitted") ~ /^[0-9]+$/ || !index($0, "|admitted=") || vf("kind") == "regression") && !((o = sg(X, "gat")) != "" && sT != "" && sT < o)) { sn(X); ss(X, "gat", sT); ss(X, "gn", SLN) }
      if (vf("kind") == "regression" && sC != "" && sS != "") { X = "regress|of=tally"; if (sg(X, "head") != sC) { sn(X); SA[X] = X "|head=" sC "|green=|bad=" }
        ss(X, "green", sdr(sg(X, "green"), sS)); ss(X, "bad", sdr(sg(X, "bad"), sS)); if (V == "green") sx(X, "green", sS); else if (V != "absent" && !sinh(sS)) sx(X, "bad", sS)
        Y = "regress|of=green"; if (sg(X, "green") != "" && sg(X, "bad") == "") { if (sg(Y, "head") != sC) { sn(Y); ss(Y, "was", sg(Y, "head")); ss(Y, "head", sC) } }
        else if (sg(Y, "head") == sC) ss(Y, "head", sg(Y, "was")) } }
    if (sE == "returned" && sY != "") { se(sK, "checks"); sx(sK, "returns", sU "-"); sc(sK, "why log") }
    if (sE ~ /^(returned|published)$/) { sdel("seen|row=" sR "|"); if (sY != "") { ss(sK, "open", ""); ss(sK, "close", sE); ss(sK, "closed", sT); delete SA["told|row=" sR] } }
    if (sE == "published") { if (vf("kind") ~ /^(queue|hand|git)$/ && sR != "" && sU >= 0) { st("landed"); sland(sK); sdel("one|of=width|"); ss(sK, "oc", ""); ss(sK, "hc", "")
        if (vf("kind") == "hand") { st("landed.hand"); sn("\001hand|n=" SLN "|" $2 "|" sh) } }
      X = "pub|" (sR != "" ? "row=" sR : "part=" vf("part")); W = sg(X, "first"); if (W == "" && vf("kind") != "") W = sT; sn(X); SA[X] = X "|first=" W "|n=" SLN "|" sh
      if (sZ != "") { se(sK, "checks"); for (i = split("runs width vr ran gates checks returns first", F, " "); i; i--) ss(sK, F[i], ""); ss(sK, "landed", sC) } }
    if (sE == "published" && sY != "") { o = -1; for (X in SA) if (index(X, "row|row=") == 1 && sg(X, "open") != "" && (W = iso2epoch(sg(X, "first"))) >= 0 && (o < 0 || W < o)) o = W
      for (X in SA) if (index(X, "iv|row=") == 1) { n = split(sg(X, "runs"), F, ","); split(F[n], H, "-"); if (o < 0 || substr(H[2], 1, index(H[2] ":", ":") - 1) + 0 < o) delete SA[X] }
      for (X in SA) if (index(X, "batch|id=") == 1) { n = split(sg(X, "rows"), F, ","); for (i = 1; i <= n; i++) if (sg("row|row=" F[i], "open") != "") break; if (i > n) delete SA[X] } }
    if (sE == "batch") { sn(X = "batch|id=" vf("id")); ss(X, "rows", vf("rows")); if (sU >= 0) for (i = split(vf("rows"), F, ","); i; i--)
      if (sg(H = "row|row=" F[i], "first") != "" && sg(H, "checks") !~ /-$/) sx(H, "checks", sU "-") }
    if (sE == "drain" && vf("state") == "stop" && sU >= 0) for (X in SA) if (index(X, "row|row=") == 1 && sg(X, "checks") ~ /-$/) se(X, "checks")
    if (sE == "proof" && vf("kind") == "regression") { st("regproof"); if (sg("count|of=regproof", "n") + 0 > 1 && !index("," vf("evidence") ",", "," sg("last|of=regrun", "log") ",")) st("second") }
    if (sE == "proof" && vf("kind") == "inherited") sn("inherited|" sh)
    else if (sE == "proof") { sn(X = "proof|kind=" vf("kind") "|question=" vf("question") "|ac=" vf("ac") "|scope=" vf("scope") "|point=" vf("point"))
      srw(X, "^(kind|question|ac|scope|point)=", sg(X, "evidence") == vf("evidence") ? "bound moved" : ""); ss(X, "n", SLN) }
    if (sE == "proof" && (V = vf("evidence")) != "") for (X in SA) if (index(X, "\001whole|") == 1 && (W = sg(X, "log")) != "" && index("," V ",", "," W ",")) ss(X, "cited", 1)
    if (MF) st("malformed")
    if (sE ~ /^(ready|published|returned)$/) { delete SA[X = "ret|row=" sR]; if (sE == "returned") { sn(X); SA[X] = X "|" $0 } }
    if (sE == "check" && vf("state") == "waiting") { sn(X = "wait|row=" sR); SA[X] = X "|run/v1|ev=check|state=waiting|row=" sR "|on=" vf("on") "|req=" vf("req") }
    if (sE ~ /^(ready|candidate|verdict|returned|published)$/) delete SA["wait|row=" sR]
    if (sE == "standing") { ss("run", "told", N = sg("run", "told") + 1); sn(X = "standing|suite=" sS "|head=" vf("head")); sc(X, "cause at against log"); ss(X, "seq", N); ss(X, "n", SLN) }
    if (sE ~ /^(drop|tree)$/ && sR != "") { sn(X = "task|row=" sR); if (sE == "drop") ss(X, "dropped", 1); else { ss(X, "tree", vf("path")); sc(X, "branch base") } }
    if (sE == "admitted") { sn(X = "debt|id=" vf("id")); sc(X, "at token suite head branch row") }
    if (sE == "void") delete SA["debt|id=" vf("id")]
    if (sE == "debt") { X = "debt|concept=" vf("concept") "|kind=" vf("kind"); if ((V = vf("burned")) != "") { delete SA[X]; sn(H = "task|row=" V); ss(H, "burned", sg(H, "burned") + 1) } else { sn(X); sw(X, "^(concept|kind)="); st("debt") } }
    if (sE == "run") { st("run"); if (vf("answers") vf("for") vf("point") vf("card") != "" || vf("log") ~ /(regression|point)[^\/]*(-run-|_[0-9a-f]+-run\.sh)/) sn("\001whole|n=" SLN "|" sh) }
    if (sE == "run" && (vf("kind") == "regression" || index(vf("log"), "regression-run-"))) { st("regrun"); if (sg("count|of=regrun", "n") + 0 > 1 && vf("starter") == "person") st("second")
      if (vf("starter") != "") { sn(X = "last|of=regrun"); ss(X, "log", vf("log")) } }
    if (sE == "hand" && (W = vf("what")) == "turn-end-unjudged") st("late")
    else if (sE == "hand") { st("hand." W); sn("\001hand|n=" SLN "|" $2 "|" sh); if (vf("needs") == "person") st("needs")
      if (W == "commit-unjudged" && sC != "") { sn(X = "unjudged|commit=" sC); ss(X, "at", sT) }
      if (W == "bypass") for (X in SA) if (index(X, "unjudged|") == 1 && index(vf("act"), sg(X, "commit"))) delete SA[X] }
    if (sE == "waiver") { st("waiver"); sn("\001waiver|" sh) }
    if (sE == "finding") { st("finding"); sn(X = "\001finding|ref=" (R = vf("ref"))); W = vf("to")
      ss(X, "state", W == "fixed" ? "fixed" : W ~ /^defer/ ? "deferred" : "open"); if (sg(X, "stated") == "") ss(X, "stated", sT); sc(X, "to severity reach title by row", 1)
      if (vf("stated") != "") ss(X, "said", vf("stated")); if (W == "deferred" || W == "defer" && vf("severity") != "") ss(X, "deferred", 1)
      if (M = vf("by") != "" && sT ~ /^[0-9][0-9][0-9][0-9]-/ && (W == "fixed" ? sR ~ /^T[0-9]+$/ : W ~ /^(defer|fix)$/ && vf("words") != "" && vf("why") != "")) {
        for (i = split("to by words why row", F, " "); i; i--) ss(X, "m" F[i], vf(F[i])); ss(X, "mat", sT) }
      if (W != "" && W != "deferred") { if ((V = sg(X, "xto")) ~ /^(fixed|carried)$/) stk(sg(X, "xrow"), "settled", R ":" V); if (W ~ /^(fixed|carried)$/ && vf("by") != "landing") stk(sR, "settled", R ":" W, 1)
        ss(X, "xto", W); ss(X, "xrow", sR) }
      if (W != "" && (i = index(R, "#"))) for (Y in SA) if (index(Y, "proof|kind=review|") == 1 && sg(Y, "evidence") == substr(R, 1, i - 1)) { ss(Y, "bound", 1)
        if (M) { n = substr(R, i + 1); V = ""; for (j = split(sg(Y, "moved"), H, ","); j; j--) if (index(H[j], n ":") != 1) V = H[j] (V == "" ? "" : ",") V; ss(Y, "moved", V (V == "" ? "" : ",") n ":" W (W == "fixed" ? ":" sR : "")) } } if (W == "fixed" && vf("by") == "landing") { ss(X, "lrow", sR); ss(X, "landing", vf("landing")) }
      if (W == "fixed" && vf("by") != "landing") { if (!(("pub|row=" sR) in SA)) st("fixed.unplaced"); else if ((o = sg("pub|row=" sR, "first")) != "" && sT > o) st("fixed") } }
    if (sE == "instruct") { X = "instruct|id=" vf("id"); V = vf("act"); if (V == "given") { sn(X); srw(X, "^id=", "disposed dto dref") } else if (V == "lifted") delete SA[X]
      else if (V == "disposed" && X in SA) { ss(X, "disposed", 1); ss(X, "dto", vf("to")); ss(X, "dref", vf("ref")) } }
    if (sE ~ /^(stop|room|order|handoff|step)$/) { sn(X = "last|of=" sE); SA[X] = X "|" sh; if (sE ~ /^(stop|room)$/ && sU >= 0) ssm(sE == "stop" ? vf("idle") != "" : vf("free") + 0 > 0 && vf("waiting") + 0 > 0) }
    if ((V = vf("by")) ~ /^standing[.]/ && (X = "rule|key=" V) in SA) { ss(X, "uses", sg(X, "uses") + 1); ss(X, "last", sT); if (!index("," sg(X, "used"), "," (W = vf("key")) "@")) sx(X, "used", W "@" substr(sT, 1, 10)) }
    if (sE == "decision") { sn(X = "\001decision|entry=" vf("entry")); sw(X, "^entry=")
      sn(X = "last|of=decision"); V = vf("d"); W = vf("entry"); sub(/^D/, "", V); sub(/^[^0-9]*/, "", W)
      if (V ~ /^[0-9]+$/ && V + 0 >= substr(sg(X, "d"), 2) + 0) ss(X, "d", "D" V); if (W ~ /^[0-9]+$/ && W + 0 >= sg(X, "entry") + 0) ss(X, "entry", W) }
    if (sE == "ruling" && ("\001ruling|id=" vf("id")) in SA) return
    if (sE ~ /^(ruling|dispatch|born|unborn|width|held)$/) { F[1] = sE == "ruling" ? "id" : sE == "width" ? "key" : "row"
      sn(X = "one|of=" sE "|" F[1] "=" vf(F[1])); if (sE ~ /^(dispatch|unborn|held)$/) { W = sh; sub("[|]?" F[1] "=[^|]*", "", W); SA[X] = X (W == "" || substr(W, 1, 1) == "|" ? "" : "|") W }
      else for (i = 3; i <= NF; i++) if (sg(X, V = substr($i, 1, index($i, "=") - 1)) == "") ss(X, V, substr($i, length(V) + 2))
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
  function sls(x,   k) { if (++SLC == 2) SEDGE = substr(x, 6); if (SLC > 2) { k = skey(x); SA[k] = x; SP[k] = ++SQ; SO[SQ] = k } }
  function sll(x,   p, n, i) { if (++LLC == 1) return; if (substr(x, 1, 2) == "  ") { SA[LK] = SA[LK] "\n" x; return }
    n = split(x, p, "|"); LK = "\001" p[1]; for (i = 2; i <= (p[1] in KL ? KL[p[1]] : n); i++) LK = LK "|" p[i]; SA[LK] = "\001" x; SP[LK] = ++SQ; SO[SQ] = LK }
  BEGIN { n = split("run:1 count:2 asked:2 sum:2 last:2 row:2 pub:2 seen:4 ret:2 wait:2 iv:2 batch:2 verdict:3 gr:2 standing:3 told:2 proof:6 ask:3 rule:2 approval:2 task:2 instruct:2 debt:2 one:3 regress:2 unjudged:2", z, " ")
    for (i = 1; i <= n; i++) { split(z[i], y, ":"); KF[y[1]] = y[2] } KL["finding"] = 2; KL["hand"] = 2; KL["landing"] = 4; KL["ruling"] = 2; KL["decision"] = 2; KL["round"] = 3; KL["whole"] = 2
    RZ["g"] = "green"; RZ["r"] = "red"; RZ["n"] = "none"; RZ["d"] = "discarded"; RZ["a"] = "absent"
    SKINDS = "run count asked sum last row task pub seen ret wait iv batch verdict gr standing told proof inherited ask rule approval instruct debt one regress unjudged"
    LKINDS = "finding hand landing waiver ruling decision round whole"
    SEND = sof + 0; SLN = sln + 0; if (si != "") { while ((getline x < si) > 0) sls(x); while ((getline x < li) > 0) sll(x) } if (!("run" in SA)) { sn("run"); ss("run", "step", ""); ss("run", "gone", 0); ss("run", "approved", ""); ss("run", "told", 0) } }
  /^\035$/ && !M { M = 1; POS = at + 0; SIN = kin != ""; next }
  SIN == 1 { if ($0 == "\036") SIN = 2; else sls($0); next }
  SIN == 2 { if ($0 == "\037") SIN = 3; else sll($0); next }
  M { _p = POS; POS += length($0) + 1; if (_p >= SEND) { SEND = POS; SLN++; SEDGE = $0; SNEW = 1; sf() } if (_p < pof) next }
  END { if (so != "") { for (X in SA) if (index(X, "standing|") == 1) { zb = sg(X, "suite"); sub(/.*\//, "", zb); zg = sg(zy = "gr|suite=" zb, "gat"); zs = sg(X, "at")
      if (sg(zy, "gn") != "" && (zg != "" && zs != "" && zg != zs ? zg > zs : sg(zy, "gn") + 0 > sg(X, "n") + 0)) delete SA[X] }
    printf "state/v1|plugin=%s|fold=%s|off=%d|lines=%d\nedge|%s\n", plugin, fold, SEND, SLN, SEDGE > so
    n = split(SKINDS, F, " "); for (j = 1; j <= n; j++) for (i = 1; i <= SQ; i++) if ((X = SO[i]) in SA && SP[X] == i && (index(X, F[j] "|") == 1 || X == F[j])) print SA[X] > so
    close(so); printf "lists/v1|plugin=%s|fold=%s|off=%d\n", plugin, fold, SEND > lo
    n = split(LKINDS, F, " "); for (j = 1; j <= n; j++) for (i = 1; i <= SQ; i++) if ((X = SO[i]) in SA && SP[X] == i && index(X, "\001" F[j] "|") == 1) print substr(SA[X], 2) > lo
    close(lo) } }'
PRESENT_FOLD=3124615347
PRESENT_FILE=""; PRESENT_KEY=""; PRESENT_WHOLE=""; _PRESENT_TEXT=""; _PRESENT_SK=0; _PRESENT_FX=""; _PRESENT_FK=""
_PRESENT_IX=""; _PRESENT_CODE=""; _PRESENT_AWK=""; _PRESENT_SRC="${BASH_SOURCE[0]}"; [[ $_PRESENT_SRC == /* ]] || _PRESENT_SRC="$PWD/$_PRESENT_SRC"
_PRESENT_ST=""; _PRESENT_LOGP=""; _PRESENT_HEAD=""; _PRESENT_EDGE=""; _PRESENT_PLUGIN=""
_PRESENT_SLOG=""; _PRESENT_SHEAD=""; _PRESENT_SEDGE=""; _PRESENT_SFILE=""; _PRESENT_STEXT=""; _PRESENT_LTEXT=""; _PRESENT_HOLD=""; _PRESENT_HOLD_KEY=""

# present_at <plan>, present_log <log> -> 0 loaded, PRESENT_KEY naming it, PRESENT_WHOLE 1 read whole; 2 no log or failed
present_at() {
  local log
  PRESENT_KEY=""; [ -f "${1:-}" ] && log="$(reader_log "$1")" || return 2
  present_log "$log"
}
present_log() {
  local log="$1" st=- src h="" off="" edge="" new i1="" i2="" i3="|" c=0 n k="" l="" ld="" sf=- sh="" se="" so="" sn=0 sw="" at pa sa
  [ -z "$_PRESENT_HOLD" ] || [ "$_PRESENT_HOLD" != "$log" ] || [ "$PRESENT_KEY" != "$_PRESENT_HOLD_KEY" ] || return 0
  PRESENT_FILE=""; PRESENT_KEY=""; PRESENT_WHOLE=""
  log_file "$log"; src="$_LOG_FILE"; [ "$src" = "$log" ] || st="${src%.log}.present"
  st="${PRESENT_STATE:-$st}"; [ "$st" = - ] || sf="${st%.present}.$PRESENT_FOLD"
  [ -n "$_PRESENT_CODE" ] || { { h="$(<"$_PRESENT_SRC")"; } 2>/dev/null; [ -n "$h" ] || return 2; _present_awk
    _present_key "$h"$'\n'"$READER_IDENTITY"$'\n'"$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_READER_FACTS_AWK"
    while IFS= read -r l; do case "$l" in *'"version"'*) l="${l#*\"version\"*\"}"; _PRESENT_PLUGIN="${l%%\"*}"; break ;; esac
    done 2>/dev/null < "${_PRESENT_SRC%/scripts/lib/*}/.claude-plugin/plugin.json"; }
  h=""; l=""
  if [ "$st" = - ]; then [ "$_PRESENT_ST" != - ] || [ "$_PRESENT_LOGP" != "$log" ] || { h="$_PRESENT_HEAD"; edge="$_PRESENT_EDGE"; ld=1; }
  elif [ -f "$st" ] && { IFS= read -r h; IFS= read -r edge; } < "$st"; then
    if [ "$_PRESENT_ST" = "$st" ] && [ "$_PRESENT_LOGP" = "$log" ] && [ "$h" = "$_PRESENT_HEAD" ] && [ "$edge" = "$_PRESENT_EDGE" ]; then ld=1
    else case "$h" in "present/v3|"*"|1")
      { IFS= read -r h; IFS= read -r edge; IFS= read -r k; IFS= read -r i1; IFS= read -r i2; IFS= read -r i3; } < "$st"
      [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$h$edge$k$i1$i2$i3"; printf 'bytes present_load %s\n' $((_LB + 6)); } 2>/dev/null >>"$BIONIC_COUNT" || : ;; esac; fi
  fi
  [ -n "$ld" ] || _PRESENT_FK=""
  if [ -n "$ld" ]; then i1="${_PRESENT_IX%%$'\n'*}"; i3="${_PRESENT_IX#*$'\n'}"; i2="${i3%%$'\n'*}"; i3="${i3#*$'\n'}"; fi
  case "$h" in "present/v3|"*) [ -z "$ld" ] && [ "$k" != "$_PRESENT_CODE" ] || { off="${h#present/v3|}"; c="${off#*|}"; off="${off%%|*}"; } ;; esac
  case "$off" in *[!0-9]*) off="" ;; esac
  if [ "$sf" = - ]; then [ "$_PRESENT_SLOG" != "$log" ] || [ -n "$_PRESENT_SFILE" ] || { sh="$_PRESENT_SHEAD"; se="edge|$_PRESENT_SEDGE"; l="${_PRESENT_LTEXT%%$'\n'*}"; }
  else { { IFS= read -r sh; IFS= read -r se; } < "$sf.state" && IFS= read -r l < "$sf.lists"; } 2>/dev/null; fi
  case "$sh" in "state/v1|plugin=$_PRESENT_PLUGIN|fold=$PRESENT_FOLD|off="*"|lines="*) so="${sh#*|off=}"; sn="${so#*|lines=}"; so="${so%%|*}" ;; esac
  case "$so$sn" in ''|*[!0-9]*) so="" ;; esac
  case "$se|$l" in "edge|"*"|lists/v1|plugin=$_PRESENT_PLUGIN|fold=$PRESENT_FOLD|off=$so") se="${se#edge|}" ;; *) so="" ;; esac
  if [ -n "$off" ] && [ -n "$so" ]; then
    _log_bytes "$edge"; pa=$((off - _LB - 1)); [ "$off" != 0 ] || pa=0
    _log_bytes "$se"; sa=$((so - _LB - 1)); [ "$so" != 0 ] || sa=0; at=$pa; [ "$sa" -ge "$pa" ] || at=$sa
    new="$(tail -c "+$((at + 1))" "$src" 2>/dev/null; printf x)"; new="${new%x}"; [ "$st" = - ] || [ -f "$st" ] || off=""
    _log_bytes "$new"; [ -z "${BIONIC_COUNT:-}" ] || printf 'bytes present_at %s\n' "$_LB" 2>/dev/null >>"$BIONIC_COUNT" || :
    _present_edge "$new" $((pa - at)) "$edge" "$off" || off=""
    _present_edge "$new" $((sa - at)) "$se" "$so" || so=""
  fi
  if [ -z "$off" ] || [ -z "$so" ]; then
    [ -z "$off" ] && h=reader_events || h=state_rebuild
    new="$(set -o pipefail; reader_lines "$log" "$h" && printf x)" || return 2; new="${new%x}"; at=0
    # The whole log is read because one set rebuilds, so the other's kept offset is proved by its edge here, or it rebuilds too.
    [ -z "$off" ] || { _log_bytes "$edge"; _present_edge "$new" $((off - _LB - 1)) "$edge" "$off" || off=""; }
    [ -z "$so" ] || { _log_bytes "$se"; _present_edge "$new" $((so - _LB - 1)) "$se" "$so" || so=""; }
    [ -n "$off" ] || { off=0 i1="" i2="" i3="|" c="" PRESENT_WHOLE=1 _PRESENT_TEXT="" _PRESENT_FK=""; }
    [ -n "$so" ] || so=0 sn=0 sw=1
  fi
  case "$new" in *$'\n'|'') ;; *$'\n'*) new="${new%$'\n'*}"$'\n' ;; *) new="" ;; esac
  _PRESENT_IX="$i1"$'\n'"$i2"$'\n'"$i3"
  _log_bytes "$new"; n=$((at + _LB))
  if [ "$n" = "$off" ] && [ "$n" = "$so" ] && [ -z "$PRESENT_WHOLE$sw" ]; then
    _PRESENT_ST="$st" _PRESENT_LOGP="$log" _PRESENT_HEAD="present/v3|$off|$c" _PRESENT_EDGE="$edge" _PRESENT_SK=0 _PRESENT_SLOG="$log" _PRESENT_SHEAD="$sh"
    _PRESENT_SEDGE="$se"; [ "$sf" = - ] || _PRESENT_SFILE="$sf.state"
    [ -z "$c" ] || _PRESENT_SK=$((c + 5)); PRESENT_KEY="$st $off"; [ "$st" = - ] || [ -z "$c" ] || PRESENT_FILE="$st"; return 0
  fi
  h="${new%$'\n'}"; h="${h:${#h}>8000?${#h}-8000:0}"
  _PRESENT_ST="" _PRESENT_SLOG=""
  _present_fold "$log" "$st" "$n" "${h##*$'\n'}" "$new" "${c:+$((c + 5))}" "$at" "$off" "$so" "$sn" "$sw" || return 2
  _PRESENT_ST="$st" _PRESENT_LOGP="$log" _PRESENT_SLOG="$log"; PRESENT_KEY="$st $n"
}
# _present_key <code> -> _PRESENT_CODE, the older answers' key: the code's bytes and its lines on one line, so a load
# reads the key back in one read, whatever the code's length
_present_key() {
  local IFS=$'\n' LC_ALL=C a g=1; case $- in *f*) g="" ;; esac
  set -f; a=($1); [ -z "$g" ] || set +f; IFS=$'\037'; _PRESENT_CODE="${#1}|${a[*]}"
}
_present_awk() { _PRESENT_AWK="$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_READER_FACTS_AWK$_PRESENT_MF_AWK$_PRESENT_STATE_AWK$_PRESENT_ANSWER_AWK$_PRESENT_WRITE_AWK"; }  # -> the program the fold hands awk
_present_edge() {  # <bytes> <at> <edge> <offset> -> 0 when the edge line ends there
  local LC_ALL=C; [ "$4" = 0 ] || [ "${1:$2:$((${#3} + 1))}" = "$3"$'\n' ]
}

# _present_fold <log> <present|-> <off> <edge> <bytes> [<kept>] <at> <p at> <s at> <s lines> <rebuild> -> all three folded
_present_fold() {
  local s="$2" f o=/dev/null d="" b sw sl t="" si="" ln
  [ -z "$6" ] || [ "$2" = - ] || o="$2"
  if [ "$2" = - ]; then [ -n "${11}" ] || t=1; elif [ -z "${11}" ]; then si="${2%.present}.$PRESENT_FOLD.state"; fi
  if [ "$2" != - ]; then d="${2%/*}/.fold"; b="${2##*/}"; b="${b%.present}.$PRESENT_FOLD"
    { [ -d "$d" ] || mkdir "$d"; } 2>/dev/null && _present_claim "$d/$b.state" && s="$d/${2##*/}" sw="$d/$b.state" sl="$d/$b.lists" || d=""; fi
  [ -n "$d" ] || { bionic_new "${TMPDIR:-/tmp}/bionic-present" && s="$BIONIC_NEW" && bionic_new "$s.s" && sw="$BIONIC_NEW" && bionic_new "$s.l" && sl="$BIONIC_NEW"; } || return 2
  f="$( { [ -z "$6" ] || [ "$2" != - ] || printf '%s' "$_PRESENT_TEXT"; printf '\035\n'; [ -z "$t" ] || printf '%s\036\n%s\037\n' "$_PRESENT_STEXT" "$_PRESENT_LTEXT"
    printf '%s' "$5"; } | PRESENT_CODE="$_PRESENT_CODE" PRESENT_EDGE="$4" LC_ALL=C awk -F'|' -v w="$s" -v off="$3" -v sk="${6:-0}" \
    -v ids="$READER_IDENTITY $PRESENT_IDS" -v at="$7" -v pof="$8" -v sof="$9" -v sln="${10}" -v si="$si" -v li="${si%.state}.lists" -v kin="$t" \
    -v so="$sw" -v lo="$sl" -v plugin="$_PRESENT_PLUGIN" -v fold="$PRESENT_FOLD" "$_PRESENT_AWK" "$o" -)" || { rm -f "$s" "$sw" "$sl"; return 2; }
  if [ -n "$d" ]; then mv -f "$s" "$sw" "$sl" "${2%/*}/" || { rm -f "$s" "$sw" "$sl"; return 2; }
    PRESENT_FILE="$2"; _PRESENT_SFILE="${2%.present}.$PRESENT_FOLD.state"; { IFS= read -r _PRESENT_SHEAD; IFS= read -r _PRESENT_SEDGE; } < "$_PRESENT_SFILE"
  else
    _PRESENT_STEXT="$(<"$sw")"$'\n'; _PRESENT_LTEXT="$(<"$sl")"$'\n'; _PRESENT_SFILE="" _PRESENT_SHEAD="${_PRESENT_STEXT%%$'\n'*}"
    ln="${_PRESENT_STEXT#*$'\n'}"; _PRESENT_SEDGE="${ln%%$'\n'*}"
    if [ "$2" = - ]; then _PRESENT_TEXT="$(<"$s")"$'\n'; rm -f "$s" "$sw" "$sl"
    else rm -f "$sw" "$sl"; mv -f "$s" "$2" || { rm -f "$s"; return 2; }; PRESENT_FILE="$2"; fi
  fi
  _PRESENT_SEDGE="${_PRESENT_SEDGE#edge|}"
  _PRESENT_IX="${f#*$'\n'}" _PRESENT_HEAD="present/v3|$3|${f%%$'\n'*}" _PRESENT_EDGE="$4" _PRESENT_SK=$((${f%%$'\n'*} + 5)) _PRESENT_FK=""
}
_present_claim() {  # <stage file> -> 0 made here or taken from a dead maker; 1 another fold holds it
  local c=1 p
  case "$-" in *C*) c=0 ;; esac
  set -C; { printf '%s\n' "$$" > "$1"; } 2>/dev/null; p=$?; [ "$c" = 0 ] || set +C
  [ "$p" != 0 ] || return 0
  IFS= read -r p < "$1" 2>/dev/null; case "$p" in ''|*[!0-9]*) return 1 ;; esac
  ! kill -0 "$p" 2>/dev/null && rm -f "$1" && _present_claim "$1"
}

# present_read [awk options] <program> -> it over the answers loaded last; 2 when none are loaded
present_read() {
  local IFS=$' \t\n' p
  [ -n "$PRESENT_KEY" ] || return 2
  p="$_LINE_FIELDS_AWK"'!_ps { if (++_pi <= _pk || $1 == "run/v1") { NR = 0; next } _ps = 1 } _pb != "" { _pn += length($0) + 1 }
    END { if (_pb != "") printf "bytes present_read %d\n", _pn >> _pb }'"${!#}"
  if [ -n "$PRESENT_FILE" ]; then awk -F'|' -v _pk="$_PRESENT_SK" -v _pb="${BIONIC_COUNT:-}" "${@:1:$#-1}" "$p" "$PRESENT_FILE"
  else printf '%s' "$_PRESENT_TEXT" | awk -F'|' -v _pk="$_PRESENT_SK" -v _pb="${BIONIC_COUNT:-}" "${@:1:$#-1}" "$p"; fi
}

# present_state, present_lists_read [awk options] <program>, and present_lists, present_both <log> [...] after a load:
# it over the state, the lists, or both (_pl is 1 on a list item); 2 none loaded
present_state() { _present_kept state 2 "$@"; }
present_lists_read() { _present_kept lists 1 "$@"; }
_present_kept() {
  local IFS=$' \t\n' k="$1" h="$2" p f t="$_PRESENT_STEXT" a=(-); shift 2
  [ -n "$PRESENT_KEY" ] && [ "$_PRESENT_SLOG" = "$_PRESENT_LOGP" ] || return 2
  p="$_LINE_FIELDS_AWK"'$1 == "lists/v1" { _pl = 1; _ps = _pi = 0; _pk = 1 } _pb != "" { _pn[_pl] += length($0) + 1 } !_ps { if (++_pi <= _pk) { NR = 0; next } _ps = 1 }
    END { if (_pb != "") for (_i in _pn) printf "bytes %s_load %d\n", _i ? "lists" : "state", _pn[_i] >> _pb }'"${!#}"
  case $k in lists) t="$_PRESENT_LTEXT" ;; both) t="$t$_PRESENT_LTEXT" ;; esac
  [ -z "$_PRESENT_SFILE" ] || { f="${_PRESENT_SFILE%.state}" t=""; a=("$f.$k"); [ "$k" != both ] || a=("$f.state" "$f.lists"); }
  printf '%s' "$t" | awk -F'|' -v _pk="$h" -v _pb="${BIONIC_COUNT:-}" "${@:1:$#-1}" "$p" "${a[@]}"
}
present_lists() { _present_fwd lists 1 "$@"; }
present_both() { _present_fwd both 2 "$@"; }
_present_fwd() { log_file "$3" || return 0; present_log "$3" 2>/dev/null || return 2; _present_kept "$1" "$2" "${@:4}"; }
# present_hold <log> -> 0 loaded and held until an append in this shell; 2 not loaded
present_hold() {
  _PRESENT_HOLD=""; present_log "$1" || return 2
  _PRESENT_HOLD="$1" _PRESENT_HOLD_KEY="$PRESENT_KEY"
}

present_facts() {
  [ -z "${1:-}" ] || present_at "$1" || return 2
  if [ "${2:-}" = - ]; then printf 'hot/v1\n%s\n' "$_PRESENT_IX"; else _present_facts; printf '%s' "$_PRESENT_FX"; fi
}
_present_facts() {
  [ "$_PRESENT_FK" != "$PRESENT_KEY" ] || return 0
  _PRESENT_FX="$(_present_lines run/v1; printf x)"; _PRESENT_FX="${_PRESENT_FX%x}"; _PRESENT_FK="$PRESENT_KEY"
  [ -z "${BIONIC_COUNT:-}" ] || { _log_bytes "$_PRESENT_FX"; printf 'bytes present_load %s\n' "$_LB"; } 2>/dev/null >>"$BIONIC_COUNT" || :
}
# _present_lines <kind> [all [<as>]] -> the kept lines of a kind, led by <as>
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
