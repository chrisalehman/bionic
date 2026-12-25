# tests/lib/door.sh — the door fixture: a repository that carries the declared release check's whole closure,
# so a test pushes a landing through the real door and the check that judges it is the repository's own copy.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR names the tree under test
#     . "$(dirname "$0")/lib/assert.sh"
#     . "$(dirname "$0")/lib/door.sh"               # sources tests/lib/world.sh when no world is open
# door_world <dir> builds the fixture repository at <dir> and prints `<root> <accepted head>`, the physical path and 40-hex head of the
# working branch `wave/x`; door_project: no plan, no session bound; door_copy <root>
# <dir>: a built fixture copied, its own plan bound. door_piece <root> <row> cuts <root>/.worktrees/<row> on `wt/<row>` off the
# accepted head and prints its path (rows T1, T2); door_run <root> <cmd> [args] runs <cmd> as the bound session with the variables
# naming the tree under test unset and PATH stripped of it, setting DOOR_OUT and DOOR_RC; door_land <root> <tree> [why] lands by hand
# through the door. DOOR_VERSION, DOOR_NAME, DOOR_SEEN, DOOR_PLAN_REL, DOOR_RUNNER, DOOR_BRANCH and DOOR_LIVE_ROW=1 are the knobs.
# The fixture commits hooks/, payload/scripts/ (SC_CEILING empty), tests/run.sh, tests/lib/ and tests/RUBRIC.md from the tree under test, so a relative
# `bash tests/lib/release-check.sh` opens the fixture's own copy, which carries one line more after the shebang: it appends where it
# ran when DOOR_SEEN names a file. The door itself, spawn-worktree.sh and session-poker.sh are the tree under test's. The release has
# room: main's one commit, tagged `door-release`, holds room.sh (400 executable and 400 comment characters) and tests/room.sh (400
# test characters, above the 213 of the largest suite a rehearsal lands), which the accepted head removes. Never landed:
# .bionic/config.yaml declaring `release-check:` and the bound plan (version 15, rows T1 build and T2 release, one `## Eval design` row).

if [ -z "${BIONIC_SCRIPTS_DIR:-}" ]; then
  echo "door.sh: BIONIC_SCRIPTS_DIR is unset — source tests/lib/resolve-roots.sh first" >&2
  return 1 2>/dev/null || exit 1
fi
if [ -z "${WORLD_ROOT:-}" ]; then
  # shellcheck source=/dev/null
  . "${BIONIC_SCRIPTS_DIR}/tests/lib/world.sh" || return 1
fi
declare -F world_get >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/worlds.sh" || return 1
declare -F run_log >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/run-log.sh" || return 1
declare -F plan_fixture_reuse >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/plan-fixture.sh" || return 1
if ! type -t bound_marker >/dev/null 2>&1; then
  # shellcheck source=/dev/null
  . "${BIONIC_SCRIPTS_DIR}/tests/lib/bound-marker.sh" || return 1
fi

[ -r "${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" ] && . "${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" \
  || { echo "door.sh: cannot load ${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" >&2; return 1 2>/dev/null || exit 1; }

DOOR_VERSION="99.0.0"
DOOR_BRANCH="${DOOR_BRANCH:-wave/x}"
# The listed name is built, never written whole: the fixture commits this file, and the name scan reads every
# file in a landing's range, so a literal here would be a hit in the fixture's own closure.
DOOR_NAME="zq-door-$((5000 + 521))"
DOOR_SEEN="$WORLD_ROOT/door-seen"
DOOR_PLAN_REL=".bionic/docs/plans/epic-x/wave-x.plan.md"
DOOR_SPAWN="${BIONIC_SCRIPTS_DIR}/payload/scripts/spawn-worktree.sh"
DOOR_POKER="${BIONIC_SCRIPTS_DIR}/hooks/session-poker.sh"
export DOOR_SEEN
# The silent claude again, from outside the tree: door_run and a rehearsal's gh PATH drop every folder of the tree, and the
# client found behind it is the real one. A stand-in is made in the world or a temporary folder, so the copy goes on PATH
# before the first claude that lies in neither nor in the tree: a caller's own still answers first.
_door_silent() {  # -> PATH set
  local n="$WORLD_ROOT/no-model" d out="" put="" w t r IFS=:
  mkdir -p "$n" && cp "${BIONIC_SCRIPTS_DIR}/tests/lib/stub-bin/claude" "$n/claude" && w="$(cd "$WORLD_ROOT" && pwd -P)" \
    && t="$(cd "${TMPDIR:-/tmp}" && pwd -P)" && r="$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)" || return 1
  for d in $PATH; do
    if [ -z "$put" ] && [ -f "$d/claude" ] && [ -x "$d/claude" ]; then
      case "$(cd "$d" && pwd -P)/" in "$w"/*|"$t"/*|"$r"/*) ;; *) put=1; out="$out:$n" ;; esac
    fi
    out="$out:$d"
  done
  [ -n "$put" ] || out="$out:$n"
  export PATH="${out#:}"
}
_door_silent || { echo "door.sh: no stand-in for claude at $WORLD_ROOT/no-model" >&2; return 1 2>/dev/null || exit 1; }

# A fixture path is a directory under WORLD_ROOT: a command run from anywhere else would act on a real checkout.
_door_inside() {  # <path> -> 0 when it lies under WORLD_ROOT
  local p w
  p="$(cd "${1:-/nonexistent}" 2>/dev/null && pwd -P)" && w="$(cd "$WORLD_ROOT" && pwd -P)" || return 1
  case "$p/" in "$w"/?*) return 0 ;; esac
  return 1
}

door_world() { _door_world door_world double "${1:-}" || maker_stop door_world "no fixture at '${1:-}'"; }          # <dir> -> `<root> <accepted head>`
door_project() { _door_world door_project none "${1:-}" || maker_stop door_project "no fixture at '${1:-}'"; }        # <dir> -> the same, with no plan and no binding

_door_world() (
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  local src="$BIONIC_SCRIPTS_DIR" me="$1" rigor="$2" dir="${3:-}" root list head rel plan
  case "$dir" in ''|*[[:space:]]*) maker_stop "$me" "name a directory, without blanks" ;; esac
  mkdir -p "$dir" && root="$(cd "$dir" && pwd -P)" || exit 1
  _door_inside "$root" || maker_stop "$me" "$root is outside WORLD_ROOT"
  [ -z "$(ls -A "$root")" ] || maker_stop "$me" "$root is not empty"
  git -C "$root" init --quiet || exit 1
  [ "$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)" = "$root" ] \
    || maker_stop "$me" "git's toplevel is not $root"
  git -C "$root" symbolic-ref HEAD refs/heads/main || exit 1
  git -C "$root" config commit.gpgsign false || exit 1

  mkdir -p "$root/payload/.claude-plugin" "$root/tests"
  cp -R "$src/hooks" "$root/hooks" && cp -R "$src/payload/scripts" "$root/payload/scripts" \
    && cp -R "$src/tests/lib" "$root/tests/lib" \
    && sed 's/^SC_CEILING=.*/SC_CEILING=""/' "$src/payload/scripts/lib/ceilings.sh" > "$root/payload/scripts/lib/ceilings.sh" && cp "$src/tests/run.sh" "$root/tests/run.sh" \
    && cp "$src/tests/RUBRIC.md" "$root/tests/RUBRIC.md" \
    && cp "$src/payload/.claude-plugin/plugin.json" "$root/payload/.claude-plugin/plugin.json" \
    && ln -s ../hooks "$root/payload/hooks" || exit 1
  git -C "$src" show HEAD:CHANGELOG.md > "$root/CHANGELOG.md" || exit 1
  awk 'NR == 1 { print; print "[ -z \"${DOOR_SEEN:-}\" ] || printf '\''pwd=%s script=%s\\n'\'' \"$(pwd -P)\" \"$(cd \"$(dirname \"$0\")\" && pwd -P)/${0##*/}\" >> \"$DOOR_SEEN\""; next } { print }' \
    "$src/tests/lib/release-check.sh" > "$root/tests/lib/release-check.sh" || exit 1
  printf '.bionic\n.bionic/\n.worktrees/\n' > "$root/.gitignore"
  awk 'BEGIN { for (i = 0; i < 4; i++) { s = ""; for (j = 0; j < 100; j++) s = s ":"; print s }
    for (i = 0; i < 4; i++) { s = "#"; for (j = 1; j < 100; j++) s = s "r"; print s } }' > "$root/room.sh" \
    && head -n 4 "$root/room.sh" > "$root/tests/room.sh" || exit 1
  git -C "$root" add -A && git -C "$root" commit --quiet -m "door: the check's closure" || exit 1
  rel="$(git -C "$root" rev-parse HEAD)" && git -C "$root" tag door-release || exit 1
  git -C "$root" checkout --quiet -b "$DOOR_BRANCH" && git -C "$root" rm --quiet room.sh tests/room.sh \
    && git -C "$root" commit --quiet -m "door: a removal leaves the release room" || exit 1
  head="$(git -C "$root" rev-parse HEAD)" || exit 1

  list="$root-names.list"
  printf '%s\n' "$DOOR_NAME" > "$list" || exit 1
  mkdir -p "$root/.bionic/tmp" "$root/.bionic/docs/record/wave-x"
  printf 'release-check: bash tests/lib/release-check.sh %s\nrelease-check-files: %s\n' "$list" \
    'tests/lib/*.sh payload/scripts/lib/*.sh hooks/session-poker.sh hooks/poker/*.sh' > "$root/.bionic/config.yaml"
  [ "$me" != door_project ] || { printf '%s %s\n' "$root" "$head"; exit 0; }
  plan="$root/$DOOR_PLAN_REL"
  mkdir -p "${plan%/*}"
  _door_page15 "$plan" "$rel" "$rigor" || exit 1
  bound_marker "$root" "$WORLD_SID" "$plan" || exit 1
  printf '%s %s\n' "$root" "$head"
)

# _door_page15 <plan> <head> <rigor> -> the run's page at 15: the header, its rows in nine cells and the Eval design,
_door_page15() {
  local lr="" le=""
  [ "${DOOR_LIVE_ROW:-}" != 1 ] || { lr='
| T9 | 9 | close | the close. The run reads its own measure last. | — | 10 | REQ-2 | .bionic/docs/record/wave-x/continuation.md | — |'
    le='
| REQ-2 | the close reads its measure | AC-2.1 | live | `bash payload/hooks/session-poker.sh landing-report --hand-holds` at the close → `total=0` | the close reads above zero |'; }
  cat > "$1" <<PLAN || return 1
---
working-branch: $DOOR_BRANCH
base-sha: $2
release: $DOOR_VERSION
rigor: $3
scale: wave
canonical_sdlc_version: 15
---
# door fixture plan (tests/lib/door.sh)

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | a library change | — | 10 | REQ-1 | payload/scripts/lib/english.sh | — |
| T2 | 4 | doc | the release $DOOR_VERSION | — | 10 | REQ-1 | CHANGELOG.md, payload/.claude-plugin/plugin.json | — |$lr

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | fixture run | AC-1.1 | hermetic | \`tests/run.sh\` | the whole run is red |$le
PLAN
  plan_fixture_reuse "$1" || return 1
  printf 'run/v1|ev=%s|at=2026-10-04T00:0%s:00Z\n' 'step|n=1' 1 'step|n=2' 2 'step|n=3' 3 'step|n=4' 4 \
    'approval|key=step3|by=fixture|said=approved' 5 'dispatch|row=T1|name=dw-T1' 6 'dispatch|row=T2|name=dw-T2' 7 \
    > "$(run_log "$1")"
}

door_copy() (  # <root> <dir> -> `<root> <accepted head>` of the copy
  local src="${1:-}" dir="${2:-}"
  case "$dir" in ''|*[[:space:]]*) echo "door_copy: name a directory, without blanks" >&2; exit 2 ;; esac
  [ -d "$src/.git" ] && [ ! -e "$dir" ] || { echo "door_copy: $src is no fixture or $dir exists" >&2; exit 2; }
  cp -R "$src" "$dir" && dir="$(cd "$dir" && pwd -P)" || exit 1
  [ "$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" = "$dir" ] || exit 1
  bound_marker "$dir" "$WORLD_SID" "$dir/$DOOR_PLAN_REL" || exit 1
  printf '%s %s\n' "$dir" "$(git -C "$dir" rev-parse "refs/heads/$DOOR_BRANCH")"
)

door_piece() (  # <root> <row> -> the tree's path
  local t="$1/.worktrees/$2"
  _door_inside "$1" || { echo "door_piece: $1 is no fixture under WORLD_ROOT" >&2; exit 2; }
  local base
  base="$(git -C "$1" rev-parse "refs/heads/$DOOR_BRANCH")" || exit 1
  git -C "$1" worktree add --quiet -b "wt/$2" "$t" "$DOOR_BRANCH" >/dev/null 2>&1 || exit 1
  ln -s "$1/.bionic" "$t/.bionic" || exit 1
  bash -c '. "$1/worktree.sh" && worktree_tree_event "$2" "$3" "dw-$4" "$5" "wt/$4" "$6" "$4"' _ \
    "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1" "$WORLD_SID" "$2" "$t" "$base" || exit 1
  printf '%s' "$t"
)

door_release() (  # <root> <tree> -> the instant the numbers were rendered for
  local root="$1" tree="$2" head now on note fl
  _door_inside "$tree" || { echo "door_release: $tree is no fixture under WORLD_ROOT" >&2; exit 2; }
  head="$(git -C "$root" rev-parse "refs/heads/$DOOR_BRANCH")" || exit 1
  # One second before now: the record's lines carry whole seconds and the report keeps a line written AT the
  # instant, so an instant in the landing's own first second would fold that landing's events into the numbers.
  now="$(date -u +%s)"
  on="$(date -u -r "$((now - 1))" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$((now - 1))" +%Y-%m-%dT%H:%M:%SZ)" || exit 1
  # The measured figures the entry states are read by release-note from the follower's newest green result, its log's
  # `Wall:` line and the `.sec` beside it; the fixture records one, so the entry holds the figures as a real one does.
  fl="$root/.bionic/docs/record/wave-x/follow-door"
  mkdir -p "${fl%/*}" && printf 'Wall: 100s · work 900s · width 3 · last x\n' > "$fl.log" \
    && printf 'a.test.sh\t301\nb.test.sh\t5\n' > "$fl.sec" \
    && bash -c '. "$1/line.sh" && LOG_AT=2026-10-19T00:00:00Z line_event "$2" follow "head=$3" result=green "log=$4"' _ \
      "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$root/$DOOR_PLAN_REL" "$head" "$fl.log" || exit 1
  "${DOOR_RUNNER:-door_run}" "$root" bash "$DOOR_POKER" release-note --at "$head" --on "$on" "$root/$DOOR_PLAN_REL"
  [ "$DOOR_RC" -eq 0 ] || { printf 'door_release: release-note refused: %s\n' "$DOOR_OUT" >&2; exit 1; }
  note="$(mktemp "$WORLD_ROOT/door-note.XXXXXX")" && printf '%s\n' "$DOOR_OUT" > "$note" || exit 1
  awk -v v="$DOOR_VERSION" -v nf="$note" '
    !done && /^## [0-9]/ { print "## " v " — 2026-10-20"; print ""; print "### The landing numbers"; print ""
      while ((getline l < nf) > 0) print l
      print ""; done = 1 }
    { print }' "$tree/CHANGELOG.md" > "$note.changelog" && mv "$note.changelog" "$tree/CHANGELOG.md" || exit 1
  jq --arg v "$DOOR_VERSION" '.version = $v' "$tree/payload/.claude-plugin/plugin.json" > "$note.plugin" \
    && mv "$note.plugin" "$tree/payload/.claude-plugin/plugin.json" || exit 1
  git -C "$tree" add CHANGELOG.md payload/.claude-plugin/plugin.json \
    && git -C "$tree" commit --quiet -m "the release $DOOR_VERSION" || exit 1
  printf '%s' "$on"
)

# door_fixture <dir> <branch> [<live>] -> the door world at <dir>/door, world_get's builder; door_get -> `<root> <accepted
# head>` of this suite's copy of it, on DOOR_BRANCH.
door_fixture() { DOOR_BRANCH="$2" DOOR_LIVE_ROW="${3:-}"; door_world "$1/door" > /dev/null; }
# called by a built name: world_get runs "${builder}_relocate"
door_fixture_relocate() { door_relocate "$@"; }
door_get() {
  local w
  w="$(world_get door door_fixture "$DOOR_BRANCH" "${DOOR_LIVE_ROW:-}")" || return 1
  printf '%s %s\n' "$w/door" "$(git -C "$w/door" rev-parse "refs/heads/$DOOR_BRANCH")"
}

# door_relocate <old> <new> -> world_relocate, then each repository's remote URLs and seal home moved from <old>'s
# paths to <new>'s: its log's copy, the session's binding and each plan's kept texts are keyed by path.
door_relocate() { world_relocate "$1" "$2" && _door_rekey "$1" "$2"; }
_door_rekey() (
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  o="$(cd "$1" && pwd -P)" && n="$(cd "$2" && pwd -P)" && . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/log.sh" \
    && bionic_need seal.sh _seal_binding_place || exit 1
  sw() { WO="$o" WN="$n" LC_ALL=C perl -0777 -pe 's/\Q$ENV{WO}\E/$ENV{WN}/g' "$1"; }
  find "$n" -name .git -type d -prune | while IFS= read -r g; do
    { git -C "${g%/.git}" config --get-regexp '^remote\..*\.url$' || :; } | while read -r k u; do
      case "$u" in "$o"/*) git -C "${g%/.git}" config "$k" "$n${u#"$o"}" || exit 1 ;; esac
    done || exit 1
    h="$g/$SEAL_HOME_NAME"; [ -d "$h" ] || continue
    for f in "$h"/*.copy; do
      l="$(sed -n 's/^log=//p' "$f" 2>/dev/null)"; case "$l" in "$o"/*) ;; *) continue ;; esac
      _LC_ASKED="" && _log_copy_place "$n${l#"$o"}" && sw "${f%.copy}.log" > "$h/.rk" && sw "$f" > "$h/.rkc" || exit 1
      rm -f "$f" "${f%.copy}.log"; mv "$h/.rk" "$_LC_COPY" && mv "$h/.rkc" "${_LC_COPY%.log}.copy" || exit 1
    done
    for f in "$h"/*.binding; do
      s="$(sed -n 's/^state=//p' "$f" 2>/dev/null)"; case "$s" in "$o"/*/.bionic) s="$n${s#"$o"}" ;; *) continue ;; esac
      _SB_ROOT="" && _seal_binding_place "${s%/.bionic}" "$(sed -n 's/^session=//p' "$f")" && sw "$f" > "$_SB_FILE" && rm -f "$f" || exit 1
    done
    find "${g%/.git}" -name '*.plan.md' -type f -not -path '*/.git/*' | while IFS= read -r p; do
      _seal_place "$o${p#"$n"}" && k="${_SEAL_FILE##*/}" && _seal_place "$p" || exit 1
      for f in "$h/${k%.seal}".*; do [ ! -f "$f" ] || { sw "$f" > "${_SEAL_FILE%.seal}.${f##*.}" && rm -f "$f"; } || exit 1; done
    done || exit 1
  done
)

door_run() {  # <root> <cmd> [args] -> DOOR_OUT, DOOR_RC
  local root="$1"
  shift
  _door_inside "$root" || { DOOR_OUT="door_run: $root is no fixture under WORLD_ROOT"; DOOR_RC=97; return 97; }
  DOOR_OUT="$(t="$BIONIC_SCRIPTS_DIR"
    cd "$root" 2>/dev/null || exit 97
    unset OLDPWD
    for n in $(compgen -e); do
      [ "$n" = PATH ] && continue
      case "${!n}" in (*"$t"*) unset "$n" 2>/dev/null ;; esac
    done
    PATH="$(printf '%s\n' "$PATH" | awk -F: -v t="$t" '{ for (i = 1; i <= NF; i++) if (index($i, t) != 1) { printf "%s%s", s, $i; s = ":" } }')"
    export PATH CLAUDE_CODE_SESSION_ID="$WORLD_SID"
    "$@" 2>&1)"; DOOR_RC=$?
}

door_land() {  # <root> <tree> -> DOOR_OUT, DOOR_RC: the tree landed by hand through the door
  door_run "$1" bash "$DOOR_SPAWN" land "$2" --by-hand --reason "${3:-door fixture}"
}

door_readers() {
  bash -c '. "$1/line.sh" && . "$1/proof.sh" || exit 1; for s in $(_proof_release_readers); do line_event "$2" verdict row=T2 "commit=$3" "suite=$s" result=green log=- admitted=1000 width=- || exit 1; done' \
    _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1/$DOOR_PLAN_REL" "$2"
}

door_seen() { cat "$DOOR_SEEN" 2>/dev/null; }
