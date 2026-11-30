# tests/close-replay.prelude.sh — the readers of a rehearsal's log that close-replay.test.sh and
# close-replay-single.test.sh both call, sourced by each after tests/lib/rehearsal.sh. Not a suite.
cr_names() {
  awk 'function out() { if (nm != "") print rc "|" nm; nm = ""; rc = "" }
    /^\$ / { out(); t = ""; v = ""
      for (i = 2; i <= NF; i++) {
        if (t == "") { if ($i ~ /\.sh$/ || $i ~ /(^|\/)gh$/) { t = $i; sub(/.*\//, "", t) }; continue }
        if ($i ~ /^[a-z][a-z-]*$/) v = v " " $i
      }
      nm = t v; next }
    /^  rc=[0-9]+  \(/ { if (nm != "") { rc = $1; sub(/^rc=/, "", rc); out() } }
    END { out() }'
}
cr_held() {
  awk -v w="$1" 'BEGIN { n = split(w, want, "|") } { have[NR] = $0 }
    END { for (i = 1; i <= n; i++) for (j = 1; j <= NR; j++)
            if (have[j] == want[i] || index(have[j], want[i] " ") == 1) { printf "%s%s", s, want[i]; s = "|"; break }
          print "" }'
}
# cr_proofs <plan> -> its proof lines, its run's log read by the proof library, an archived plan's through its origin.
# Written in one write, so a reader that stops at its first match (grep -q) never leaves a write unread under pipefail.
cr_proofs() {
  local o
  o="$(bash -c '. "$1/payload/scripts/lib/proof.sh" && proof_lines "$2"' _ "$BIONIC_SCRIPTS_DIR" "$1" 2>/dev/null)"
  [ -z "$o" ] || printf '%s\n' "$o"
}
