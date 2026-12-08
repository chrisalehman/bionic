# tests/lib/landing-world.sh — THE LANDING'S MODEL WORLD: a world root the commit gate admits, a row's launch line on
# the session's roster, the carrier's environment, and the wait for the line's carry (tests/lib/carry.sh)
#     . "$(dirname "$0")/lib/landing-world.sh"
# The caller sets LL_HERE (the tests folder ll_carrier_env loads roster-row.sh from) and defines ll_plan (a root's plan path).

declare -F world_repo >/dev/null 2>&1 || { [ -r "${BASH_SOURCE[0]%/*}/world.sh" ] && . "${BASH_SOURCE[0]%/*}/world.sh"; } \
  || { echo "landing-world.sh: cannot load ${BASH_SOURCE[0]%/*}/world.sh" >&2; return 1; }
. "${BASH_SOURCE[0]%/*}/worlds.sh" || { echo "landing-world.sh: cannot load ${BASH_SOURCE[0]%/*}/worlds.sh" >&2; return 1; }
. "${BASH_SOURCE[0]%/*}/carry.sh" || { echo "landing-world.sh: cannot load ${BASH_SOURCE[0]%/*}/carry.sh" >&2; return 1; }

ll_build() { world_repo > /dev/null; }  # <dir>: the model world's repository, made inside <dir> (the worlds.sh builder)

# The copy's seal and its session binding are named by hashes of the old paths, so both are made again at the new root.
# called by a built name: world_get runs "${builder}_relocate"
ll_build_relocate() (  # <old> <new>
  world_relocate "$1" "$2" || exit 1
  set -- "$2"/repo.*
  [ -d "$1/.git" ] || exit 1
  rm -rf "$1/.git/bionic-seal"
  . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/seal.sh" && . "${BASH_SOURCE[0]%/*}/seal-fixture.sh" || exit 1
  seal_fixture "$(ll_plan "$1")" && seal_binding_put "$1" "$WORLD_SID" "$(ll_plan "$1")"
)

ll_world() {  # -> a world root, a private copy of the run's one build; its plan admitted by the real commit gate
  local w r
  w="$(world_get lw ll_build)" || return 1
  set -- "$w"/repo.*
  r="$1"
  [ -n "$r" ] && [ "$(git -C "$r" rev-parse --show-toplevel 2>/dev/null)" = "$r" ] || return 1
  printf '%s' "$r"
}

# A landing runs the suites its change adds or changes, so the row's launch line names none: each named suite the row's
# tree holds gets one comment line, committed, and the landing runs it. A name the tree lacks adds nothing.
ll_launch() {  # <root> <row> <suites, split by commas or blanks, bare or by path> [<roster field>...]
  local r="$1" t="$2" l="$3" s f n=0
  shift 3
  printf '%s|row=%s\n' \
    "$(roster_row_fixture status=intended session="$WORLD_SID" name="wx-$t" agent_id="b00$t" plan="$(ll_plan "$r")" "$@")" \
    "$t" >> "$r/.bionic/tmp/roster-$WORLD_SID.state"
  [ -d "$r/.worktrees/$t" ] || return 0
  for s in $(printf '%s' "$l" | tr ',' ' '); do
    case "$s" in */*) f="${s#./}" ;; *) f="tests/$s" ;; esac
    f="${f%.test.sh}.test.sh"
    [ -f "$r/.worktrees/$t/$f" ] || continue
    printf '# touched by the landing fixture\n' >> "$r/.worktrees/$t/$f" && git -C "$r/.worktrees/$t" add -- "$f" && n=$((n + 1))
  done
  [ "$n" = 0 ] || git -C "$r/.worktrees/$t" commit -qm "$t: touches the suites it lands on"
}

ll_carrier_env() {
  . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/roster.sh" || return 1
  . "$LL_HERE/lib/roster-row.sh" || return 1
  export CLAUDE_CONFIG_DIR="$WORLD_ROOT/home"
  mkdir -p "$CLAUDE_CONFIG_DIR/bionic"; printf '80\n' > "$CLAUDE_CONFIG_DIR/bionic/share"
  export CLAUDE_CODE_SESSION_ID="$WORLD_SID" BIONIC_GATE_POLL=0.1 BIONIC_LINE_POLL=0.2
  world_machine 8 8192 40 0.5
  world_clock 1000
  export LL_SIG="$WORLD_ROOT/sig"; mkdir -p "$LL_SIG"
}
