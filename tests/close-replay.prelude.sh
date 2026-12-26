# tests/close-replay.prelude.sh — the readers of a rehearsal's log that
# close-replay-single.test.sh calls, and the rehearsal and world they read through, sourced after
# tests/lib/assert.sh. Not a suite. CR_LOADED says whether tests/lib/rehearsal.sh loaded; the suite reports it.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
CR_LOADED=0
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/rehearsal.sh" && CR_LOADED=1
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh" || { echo "close-replay.prelude.sh: cannot load tests/lib/world.sh" >&2; exit 1; }
cr_names() {
  awk 'function out() { if (nm != "") print rc "|" nm; nm = ""; rc = "" }
    /^\$ / { out(); t = ""; v = ""
      for (i = 2; i <= NF; i++) {
        if ($i ~ /\/typed\.sh$/) continue  # the program is the one it plays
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
