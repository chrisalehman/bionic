# tests/lib/worlds.sh — a fixture world built once a run, copied for each suite that asks. Source after resolve-roots.sh.
# world_get <name> <builder> [args] -> the path of a private, writable copy under WORLD_ROOT. `<builder> <dir> [args]`
# builds into the empty <dir> from inside it, with WORLD_ROOT=<dir>, writing nothing outside and reading only its args;
# name and args are the key. Under tests/run.sh's store (BIONIC_TEST_WORLDS, for its own tree) the first asker builds
# under a lock, makes the world read-only and writes `ready`; each asker copies it by `<builder>_relocate <old> <new>`,
# else world_relocate. A failed build writes `failed`: every asker prints it and returns 1. By hand, each call builds.
# world_relocate <old> <new>: a writable clone, <old> rewritten to <new> in symlinks and in text outside git's files,
# linked worktrees repaired. world_shared <name> <builder> [args] -> the path of the world's read-only master, built the
# first time it is asked for; world_clone <name> <builder> [args] -> a writable clone of the master for one section.
# Both keep the master in a file under WORLD_ROOT, so the answer holds across `$( )`: the world is built once for the
# file, and a section that writes into the master is refused by the disk. bash 3.2.

if [ -z "${BIONIC_SCRIPTS_DIR:-}" ]; then
  echo "worlds.sh: BIONIC_SCRIPTS_DIR is unset — source tests/lib/resolve-roots.sh first" >&2
  return 1 2>/dev/null || exit 1
fi
if [ -z "${WORLD_ROOT:-}" ]; then
  # shellcheck source=/dev/null
  . "${BIONIC_SCRIPTS_DIR}/tests/lib/world.sh" || return 1
fi
declare -F _slots_live >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/slots.sh" || return 1

# The run's store serves only suites of the tree the run was started in: a fixture tree's suites inherit the variable.
_worlds_store() {
  local t=""
  [ -n "${BIONIC_TEST_WORLDS:-}" ] && [ -d "$BIONIC_TEST_WORLDS" ] || return 1
  { read -r t < "$BIONIC_TEST_WORLDS/tree"; } 2>/dev/null
  [ -n "$t" ] && [ "$t" = "$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)" ]
}

_worlds_build() {  # <dir> <log> <builder> [args] -> the builder's rc, its output in <log>
  local dir="$1" log="$2" b="$3"
  shift 3
  ( unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    cd "$dir" || exit 1
    WORLD_ROOT="$dir"; export WORLD_ROOT
    "$b" "$dir" "$@" ) > "$log" 2>&1 < /dev/null
}

_worlds_failed() {  # <name> <failed line> <log> -> 1, the line and the log's tail on stderr
  printf 'world_get: %s %s\n' "$1" "$2" >&2
  tail -15 "$3" 2>/dev/null | sed 's/^/  | /' >&2
  return 1
}

_worlds_relocator() {  # <builder> -> the function that copies the builder's world
  if declare -F "${1}_relocate" >/dev/null 2>&1; then printf '%s' "${1}_relocate"; else printf 'world_relocate'; fi
}

world_relocate() (  # <old> <new>
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  old="${1:-}" new="${2:-}"
  [ -d "$old" ] && [ -n "$new" ] && [ ! -e "$new" ] || { echo "world_relocate: no world at '$old' or '$new' exists" >&2; exit 2; }
  { cp -cRp "$old" "$new" 2>/dev/null || { rm -rf "$new"; cp -Rp "$old" "$new"; }; } && chmod -R u+w "$new" || exit 1
  old="$(cd "$old" && pwd -P)" && new="$(cd "$new" && pwd -P)" || exit 1
  find "$new" -type l | while IFS= read -r l; do
    t="$(readlink "$l")"
    case "$t" in "$old"|"$old"/*) ln -sfn "$new${t#"$old"}" "$l" || exit 1 ;; esac
  done || exit 1
  { LC_ALL=C /usr/bin/grep -rlF --exclude-dir=.git --exclude=.git -- "$old" "$new" 2>/dev/null || :; } | while IFS= read -r f; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    WO="$old" WN="$new" LC_ALL=C perl -0777 -pi -e 's/\Q$ENV{WO}\E/$ENV{WN}/g' "$f" || exit 1
  done || exit 1
  find "$new" -name .git -type d -prune | while IFS= read -r g; do
    top="${g%/.git}"
    set --
    while IFS= read -r w; do
      case "$w" in "worktree $old"/*)
        # git repairs only a folder that is there; a gone one keeps its record, pointed at the copy as its build's is.
        if [ -d "$new${w#"worktree $old"}" ]; then set -- "$@" "$new${w#"worktree $old"}"
        else
          for a in "$g"/worktrees/*/gitdir; do
            [ "$(cat "$a" 2>/dev/null)" != "${w#worktree }/.git" ] || printf '%s/.git\n' "$new${w#"worktree $old"}" > "$a" || exit 1
          done
        fi ;;
      esac
    done <<EOF
$(git -C "$top" worktree list --porcelain 2>/dev/null)
EOF
    [ "$#" -eq 0 ] || git -C "$top" worktree repair "$@" > /dev/null 2>&1 || exit 1
  done || exit 1
)

world_get() {  # <name> <builder> [args...]
  local name="${1:-}" builder="${2:-}" key store at copy n pid since t0
  case "$name" in ''|*[!A-Za-z0-9_.-]*) echo "world_get: name a world with [A-Za-z0-9_.-]" >&2; return 2 ;; esac
  declare -F "$builder" >/dev/null 2>&1 || { echo "world_get: no builder function '$builder'" >&2; return 2; }
  shift 2
  copy="$(mktemp -d "$WORLD_ROOT/$name.XXXXXX")" && copy="$(cd "$copy" && pwd -P)" || return 1
  if ! _worlds_store; then
    _worlds_build "$copy" "$copy.log" "$builder" "$@" \
      || { _worlds_failed "$name" "failed rc=$? log=$copy.log" "$copy.log"; return 1; }
    printf '%s\n' "$copy"
    return 0
  fi
  key="$(printf '%s\n' "$builder" "$@" | cksum | tr ' ' '-')"
  store="$(cd "$BIONIC_TEST_WORLDS" && pwd -P)/$name.$key"
  mkdir -p "$store" || return 1
  while [ ! -f "$store/ready" ] && [ ! -f "$store/failed" ]; do
    if mkdir "$store/lock" 2>/dev/null; then
      printf '%s\n%s\n' "$$" "$(_slots_since "$$")" > "$store/lock/holder"
      rm -rf "$store/world"; mkdir "$store/world" || return 1
      t0="$SECONDS"
      if _worlds_build "$store/world" "$store/build.log" "$builder" "$@"; then
        chmod -R a-w "$store/world"
        printf 'pid=%s seconds=%s\n' "$$" "$((SECONDS - t0))" > "$store/ready"
      else
        printf 'failed rc=%s log=%s\n' "$?" "$store/build.log" > "$store/failed"
      fi
      break
    fi
    pid="" since=""
    { { read -r pid; read -r since; } < "$store/lock/holder"; } 2>/dev/null
    if [ -n "$pid" ] && ! _slots_live "$pid" "$since" && [ ! -f "$store/ready" ] && [ ! -f "$store/failed" ]; then
      mv "$store/lock" "$store/lock.dead.$$" 2>/dev/null && rm -rf "$store/lock.dead.$$"
      continue
    fi
    sleep 0.2
  done
  [ ! -f "$store/failed" ] || { _worlds_failed "$name" "$(cat "$store/failed")" "$store/build.log"; return 1; }
  rmdir "$copy" || return 1
  at="$(_worlds_relocator "$builder")"
  "$at" "$store/world" "$copy" || { echo "world_get: $name: $at could not copy $store/world" >&2; return 1; }
  printf '%s\n' "$copy"
}

# The master is a world_get copy, made read-only; its path is the one line of $WORLD_ROOT/shared/<name>.<key>.
world_shared() {  # <name> <builder> [args...]
  local name="${1:-}" builder="${2:-}" key reg master
  case "$name" in ''|*[!A-Za-z0-9_.-]*) echo "world_shared: name a world with [A-Za-z0-9_.-]" >&2; return 2 ;; esac
  declare -F "$builder" >/dev/null 2>&1 || { echo "world_shared: no builder function '$builder'" >&2; return 2; }
  shift 2
  key="$(printf '%s\n' "$builder" "$@" | cksum | tr ' ' '-')"
  reg="$WORLD_ROOT/shared/$name.$key"
  if [ ! -s "$reg" ]; then
    master="$(world_get "$name" "$builder" "$@")" || return 1
    chmod -R a-w "$master" && mkdir -p "$WORLD_ROOT/shared" && printf '%s\n' "$master" > "$reg" || return 1
  fi
  { read -r master; } < "$reg"
  printf '%s\n' "$master"
}

world_clone() {  # <name> <builder> [args...]
  local name="${1:-}" builder="${2:-}" master clone
  master="$(world_shared "$@")" || return
  clone="$(mktemp -d "$WORLD_ROOT/$name.XXXXXX")" && rmdir "$clone" || return 1
  "$(_worlds_relocator "$builder")" "$master" "$clone" || { echo "world_clone: $name: could not copy $master" >&2; return 1; }
  printf '%s\n' "$clone"
}
