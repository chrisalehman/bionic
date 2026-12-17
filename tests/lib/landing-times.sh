#!/bin/bash
# tests/lib/landing-times.sh — the landing times of a run, read from its log and written nowhere.
#     bash tests/lib/landing-times.sh <run.log>
# One line per row's newest queue landing, then one summary line:
#     <row> ready=<ISO> landed=<ISO> minutes=<m> tests=<m>m slowest-wait=<row>/<suite>:<m>m|-
#     landings: <n> · ready-to-landed median=<m>m p75=<m>m max=<m>m · tests total=<m>m over <n> runs
# A landing's window is its row's first `ready` since it last landed to its `published kind=queue`; minutes is the window,
# and median and p75 interpolate linearly as the landing report (hooks/poker/line.sh) does, so the same log gives the same
# median. tests sums the `actual=` seconds of the row's own verdicts inside the window. A verdict counts when it is a
# judged one at the row's own commit: not a regression run, a probe, a reuse or a carry (those ran at another time).
# slowest-wait is the other row's suite that held the landing's gate longest: the overlap of each verdict's `asked=` to
# `admitted=` with another row's `admitted=` to `at=`, summed per suite; `-` when it never waited on one.
# A row with no `ready` before its landing has no window and is left out.

[ $# -eq 1 ] && [ -f "$1" ] || { echo "usage: bash tests/lib/landing-times.sh <run.log>" >&2; exit 2; }
_LT_LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../payload/scripts/lib" 2>/dev/null && pwd -P)" \
  && . "$_LT_LIB/time.sh" || { echo "landing-times.sh: cannot load the time library" >&2; exit 1; }

awk -F'|' "$_TIME_ISO_AWK"'
function kv(k,   i, p) { for (i = 2; i <= NF; i++) if (index($i, k "=") == 1) return substr($i, length(k) + 2); return "" }
function num(s) { return s ~ /^[0-9]+$/ }
function pct(a, n, p,   i, j, t, pos, lo) {
  if (n == 0) return 0
  for (i = 1; i < n; i++) for (j = i + 1; j <= n; j++) if (a[j] < a[i]) { t = a[i]; a[i] = a[j]; a[j] = t }
  pos = p * (n - 1) + 1; lo = int(pos)
  return lo < n ? a[lo] + (a[lo + 1] - a[lo]) * (pos - lo) : a[n]
}
function ov(a, b, c, d) { a = a > c ? a : c; b = b < d ? b : d; return b > a ? b - a : 0 }
$2 == "ev=ready" && !(kv("row") in RY) { RY[kv("row")] = iso2epoch(kv("at")); RI[kv("row")] = kv("at") }
$2 == "ev=published" && kv("kind") == "queue" && (w = kv("row")) in RY && iso2epoch(kv("at")) >= 0 {
  if (!(w in LI)) { LI[w] = ++nl; LR[nl] = w }
  i = LI[w]; L0[i] = RY[w]; L1[i] = iso2epoch(kv("at")); LRI[i] = RI[w]; LLI[i] = kv("at"); delete RY[w]
}
$2 == "ev=published" { delete RY[kv("row")] }
$2 == "ev=verdict" && kv("kind") != "regression" && kv("row") != "-" && kv("probe") == "" && kv("carried") == "" && kv("reused") == "" \
  && kv("result") ~ /^(green|red|none|discarded|absent)$/ && (e = iso2epoch(kv("at"))) >= 0 {
  v = ++nv; VR[v] = kv("row"); VS[v] = kv("suite"); VE[v] = e; VA[v] = num(kv("asked")) ? kv("asked") + 0 : -1
  VD[v] = num(kv("admitted")) ? kv("admitted") + 0 : -1; VT[v] = num(kv("actual")) ? kv("actual") + 0 : 0
}
END {
  for (i = 1; i <= nl; i++) {
    split("", WS); split("", WO); nw = 0; tt = 0
    for (v = 1; v <= nv; v++) if (VR[v] == LR[i] && VE[v] >= L0[i] && VE[v] <= L1[i]) {
      tt += VT[v]; nt++; ttl += VT[v]
      if (VA[v] >= 0 && VD[v] > VA[v]) for (u = 1; u <= nv; u++) if (VR[u] != LR[i] && VD[u] >= 0 && (o = ov(VA[v], VD[v], VD[u], VE[u])) > 0) {
        k = VR[u] "/" VS[u]; if (!(k in WS)) WO[++nw] = k; WS[k] += o }
    }
    best = ""; for (j = 1; j <= nw; j++) if (best == "" || WS[WO[j]] > WS[best]) best = WO[j]
    m = (L1[i] - L0[i]) / 60; mins[i] = m
    sw = "-"; if (best != "") sw = sprintf("%s:%.1fm", best, WS[best] / 60)
    printf "%s ready=%s landed=%s minutes=%.1f tests=%.1fm slowest-wait=%s\n", LR[i], LRI[i], LLI[i], m, tt / 60, sw
  }
  printf "landings: %d · ready-to-landed median=%.1fm p75=%.1fm max=%.1fm · tests total=%.1fm over %d runs\n", nl, pct(mins, nl, 0.5), pct(mins, nl, 0.75), pct(mins, nl, 1), ttl / 60, nt
}' "$1"
