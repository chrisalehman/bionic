# tests/door-landing.prelude.sh — the half of the door-landing suite both parts share, sourced by
# tests/door-landing.test.sh and tests/door-landing-2.test.sh after resolve-roots.sh and assert.sh; it is not a suite.
# It builds the door fixture once, stopping the suite when none is built, and holds the helpers both parts call.

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
DL_LOADED=0
# shellcheck source=/dev/null
. "$(dirname "$0")/lib/door.sh" && DL_LOADED=1
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh" || { echo "door-landing.prelude.sh: cannot load tests/lib/world.sh" >&2; exit 1; }

setup_section "the door fixture, built once"

DW=""; DW_HEAD=""
DL_T0="$(date +%s)"
if [ "$DL_LOADED" = 1 ]; then read -r DW DW_HEAD <<EOF
$(door_get)
EOF
fi
DL_BUILD=$(( $(date +%s) - DL_T0 ))
echo "door_get: built in ${DL_BUILD} s at ${DW:-<nothing>}"
if [ "$DL_LOADED" != 1 ] || [ -z "$DW" ] || [ ! -d "$DW/.git" ]; then
  finish
fi

dl_record() { cat "$1/.bionic/docs/record/wave-x/run.log" 2>/dev/null; }   # <root> -> the run's log, which holds its landings
dl_head() { git -C "$1" rev-parse --verify -q refs/heads/wave/x; }   # <root>
dl_commit() { _door_inside "$1" && git -C "$1" add -A >/dev/null 2>&1 && git -C "$1" commit --quiet -m "$2"; }   # <tree> <message>
# dl_lib_row <root> [in-place] -> the library row T1 landed by hand; in place, it upper-cases the first comment line
# holding no digit, so no size grows and the lint finds no citation.
dl_lib_row() {
  local p t0="$SECONDS" f
  p="$(door_piece "$1" T1)" || return 1
  f="$p/payload/scripts/lib/said.sh"
  if [ "${2:-}" = in-place ]; then
    LC_ALL=C awk '!d && NR > 1 && /^#.*[a-z]/ && !/[0-9]/ { $0 = toupper($0); d = 1 } 1' "$f" > "$f.new" \
      && mv "$f.new" "$f" || return 1
  else
    printf 'door_landed() { :; }\n' >> "$f"
  fi
  dl_commit "$p" "a library change" && door_land "$1" "$p"
  echo "door: T1 landed by hand in $((SECONDS - t0)) s (rc ${DOOR_RC})"
}
# dl_release_row <root> -> DL_P2 the release row's tree, landed by hand, the sentinel emptied first.
dl_release_row() {
  DL_P2="$(door_piece "$1" T2)" && door_release "$1" "$DL_P2" >/dev/null || return 1
  DL_P2_HEAD="$(git -C "$DL_P2" rev-parse HEAD)"
  : > "$DOOR_SEEN"
  local t0="$SECONDS"
  door_land "$1" "$DL_P2"
  echo "door: T2 landed by hand in $((SECONDS - t0)) s (rc ${DOOR_RC})"
}
# dl_check <root> <base> <head> [<release>] -> DOOR_OUT, DOOR_RC: the declared check run as the verb runs it; the verb's own run
# folds the whole changelog and costs a minute, so the mutant and the control read the check alone.
dl_check() {
  door_run "$1" env BIONIC_CHECK_BASE="$2" BIONIC_CHECK_HEAD="$3" BIONIC_CHECK_RELEASE="${4:-}" BIONIC_CHECK_TREE="$1" bash tests/lib/release-check.sh "$DL_LIST"
}

dl_judge_at() {
  local p="$1/$DOOR_PLAN_REL"
  _door_inside "$1" && sed -i.orig "s/^base-sha: .*/base-sha: $(dl_head "$1")/" "$p" && rm -f "$p.orig" && seal_fixture "$p"
}
dl_release() { git -C "$1" rev-parse door-release; }   # <root> -> the world's release, the judge its plan names
# dl_seen_judge <root> -> `<runs> <judged>`: the sentinel's lines, and of them the runs made in a landing tree by the
# copy that tree holds, unmarked.
dl_seen_judge() {
  door_seen | awk -v r="$1/.bionic/tmp/landing/" '
    { n++ }
    index($0, "pwd=" r) == 1 { t = substr($0, 5); sub(/ .*$/, "", t)
      if (t ~ /\/[0-9]+$/ && $0 == "pwd=" t " script=" t "/tests/lib/release-check.sh") k++ }
    END { print n + 0, k + 0 }'
}

DL_DECL="$(sed -n 's/^release-check: //p' "$DW/.bionic/config.yaml" 2>/dev/null)"
DL_LIST="${DL_DECL##* }"
dl_judged() { dl_record "$1" | /usr/bin/grep "^run/v1|ev=published|row=$2|.*|kind=hand|" | tail -1 | tr '|' '\n' | /usr/bin/grep -E '^(judged-by|changed-here)=' | paste -sd' ' -; }   # <root> <row>
dl_published() { dl_record "$1" | /usr/bin/grep -F "run/v1|ev=published|row=$2|"; }   # <root> <row>
