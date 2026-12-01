# tests/lib/resolve-roots.sh — the path-resolution seam: where the scripts under test live.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # from tests/*.test.sh
#     . "$(dirname "$0")/../tests/lib/resolve-roots.sh"   # from hooks/ or lib/
# Exports three roots, each env-overridable and defaulting into this checkout (a directory however it came to exist):
#     BIONIC_HOOKS_DIR    <repo>/hooks     hook scripts
#     BIONIC_SKILLS_DIR   <repo>/skills    skill trees (canonical-sdlc, ...)
#     BIONIC_SCRIPTS_DIR  <repo>           root scripts (claude-bootstrap.sh, ...)
# <repo> comes from ${BASH_SOURCE[0]}, two levels up from tests/lib, because `$0` in a sourced file is the caller's and
# $(pwd) is wherever the runner was; without BASH_SOURCE it fails loudly. An override is taken verbatim (pass an absolute
# path); an empty one counts as unset. Sourcing twice keeps the first pass's values.

if [ -z "${BASH_SOURCE[0]:-}" ]; then
  echo "resolve-roots.sh: BASH_SOURCE unavailable — source this from bash" >&2
  # shellcheck disable=SC2317  # reached when this file is executed, not sourced
  return 1 2>/dev/null || exit 1
fi

# ── Hand-run parity: one interpreter, however the suite was started.
# Payload scripts pin `#!/bin/bash` and tests/run.sh pins its children to `/bin/bash`; a suite typed at a prompt would
# take whatever `bash` is first on PATH (5.3 under Homebrew). This re-execs under /bin/bash to give that run the same
# interpreter.
# The test is the running interpreter, never a marker: `tests/run.sh` exports BIONIC_TEST_INTERPRETER_PINNED to every
# descendant, so a guard keyed on it would skip the pin silently in a hand-run started from inside a suite. The marker
# is still exported, as a record that a run built the pin.
# After `exec /bin/bash "$0"`, `$BASH` is `/bin/bash`, so the pin fires once; against a `/bin/bash` that is a wrapper for
# another shell, the target is asked once on the re-exec path, and one that does not report itself is announced on stderr
# instead of exec'd.
# tests/run.sh is exempt, by its own name (as in tests/lib/assert.sh): it builds the pin for its whole run with
# `bionic_interpreter_pin` below, and re-executing it part-way through would restart the run.
# `$0` must be a readable file, and `/bin/bash` must exist and be executable; otherwise no re-exec is tried.
# ── The interpreter pin: one function, owned here.
# bionic_interpreter_pin <root> builds <root>/pin holding `bash -> /bin/bash`, puts it first on PATH and exports PATH and
# the record marker; the rest of PATH is the caller's. The runner's root is its temp root; a hand-run suite's is one
# directory per user under the temp directory, made once, reused, never removed (a child may resolve `bash` through it),
# and an entry already there is never replaced.
# The root must be absolute (`<root> is not an absolute path`, before any walk, never repaired with $PWD: a relative
# walk would judge the cwd and below, while PATH carries the absolute path through every ancestor). A control character
# in it is refused first (`<root> carries a control character`); every line printed shows one as `?`.
# The pin's whole path is judged from `/` down by _bionic_pin_open, component by component, stopping at the first open
# one: whoever can write a directory holding a component can swap it between the check and a child's `bash`, and under
# a shared /tmp anyone can plant the predictable per-user root first. A directory is open when ANY of these holds:
#   - group or others can write it by MODE and the sticky bit is not set (`any`, for the root and the pin, drops that
#     exemption);
#   - its ACL lets anyone but its owner change what it holds. macOS `ls -lde`: an `allow` entry carrying add_file,
#     add_subdirectory, delete_child, write, delete, append, writesecurity or chown; deny-only, read-only, the owner's
#     own and `only_inherit` entries do not count. Linux `getfacl -p`: a NAMED user or group entry, the owner's excepted,
#     with `w` effective; the base entries and `default:` entries are skipped;
#   - its owner is not trusted by _bionic_pin_trusted: this user, root, or the owner of `/` (in an unprivileged Linux user
#     namespace unmapped uids, root's and `/`'s included, read as the overflow uid, so those directories are judged by
#     mode and ACL; a MAPPED other uid is refused). An owner that cannot be read refuses;
#   - it does not exist: a parent absent at judging time could be made by another user before the mkdir, so a missing
#     path is refused where the walk meets it, as `<path> is not a directory`.
# A LINK on the path is refused when its OWN owner (read without following) is not trusted, since its owner may repoint
# it; its target is then walked the same way, to 16 links.
# The root and the pin go through _bionic_pin_hold: made if nothing is there (`cannot make <path>`), the entry's own
# owner read without following (_bionic_pin_entry: this user's, else `<path> does not exist`), then the `-L` test, then
# the judge; once the owner read finds this user's entry, no one else can replace it in a sticky or 0700 holder. PATH
# carries the pin's PHYSICAL path (`cd -P`, `pwd -P`), because a logical `cd` drops `<component>/..` as text while the
# kernel resolves `..` through the link. _bionic_pin_owner prints the raw uid and is the one place a test stubs `stat`;
# the root and the pin must be owned by THIS user (`-O`). A refusal returns non-zero, pins nothing, leaves PATH alone,
# prints this seam's line once naming the check, and leaves the reason in _BIONIC_PIN_WHY (empty when built) for the
# hand-run path.
_bionic_pin_judge() {
  if [ ! -d "$1" ]; then echo "$1 is not a directory"
  elif [ ! -O "$1" ]; then echo "$1 is not owned by this user"
  elif _bionic_pin_open "$1" any; then echo "$1 $_BIONIC_PIN_OPEN"
  fi
}
_bionic_pin_acl_ls() {
  local owner line who rights tok got
  owner="$(printf '%s\n' "$1" | sed 1q | awk '{print $3}')"
  printf '%s\n' "$1" | sed 1d | while IFS= read -r line; do
    case "$line" in *" allow "*) ;; *) continue ;; esac
    who="${line#*: }"; rights="${who#* allow }"; who="${who%% allow *}"; who="${who% inherited}"
    [ "$who" != "user:$owner" ] || continue
    case ",$rights," in *,only_inherit,*) continue ;; esac
    got=""
    for tok in add_file add_subdirectory delete_child write delete append writesecurity chown; do
      case ",$rights," in *",$tok,"*) got="${got:+$got,}$tok" ;; esac
    done
    [ -z "$got" ] || { echo "$who $got"; break; }
  done
}
_bionic_pin_acl_getfacl() {
  local line kind rest name perm owner=""
  getfacl -p "$1" 2>/dev/null | while IFS= read -r line; do
    case "$line" in "# owner: "*) owner="${line#\# owner: }"; continue ;; "#"*|""|default:*) continue ;; esac
    kind="${line%%:*}"; rest="${line#*:}"; name="${rest%%:*}"; perm="${rest#*:}"
    [ -n "$name" ] || continue
    [ "$kind:$name" != "user:$owner" ] || continue
    perm="${perm%%[ 	]*}"
    case "$line" in *"#effective:"*) perm="${line##*#effective:}" ;; esac
    case "$perm" in ?w*) ;; *) continue ;; esac
    echo "$kind${name:+:$name} write"
    break
  done
}
_bionic_pin_owner() {
  local follow="-L"
  [ "${2:-}" != nofollow ] || follow=""
  stat $follow -c %u "$1" 2>/dev/null || stat $follow -f %u "$1" 2>/dev/null
}
_BIONIC_PIN_TRUSTED_WHO="you, root or the owner of /"
_bionic_pin_trusted() {
  [ -n "$1" ] || return 1
  case "$1" in 0|"$UID") return 0 ;; esac
  [ "$1" = "$(_bionic_pin_owner /)" ]
}
_BIONIC_PIN_ACL=""
_bionic_pin_acl() {
  local nl=$'\n'
  _BIONIC_PIN_ACL=""
  case "$2" in *"$nl"*) _BIONIC_PIN_ACL="$(_bionic_pin_acl_ls "$2")" ;; esac
  [ -n "$_BIONIC_PIN_ACL" ] || ! command -v getfacl >/dev/null 2>&1 || _BIONIC_PIN_ACL="$(_bionic_pin_acl_getfacl "$1")"
}
_bionic_pin_open() {
  local out mode owner sticky="" nl=$'\n'
  _BIONIC_PIN_OPEN=""
  [ -e "$1" ] || { _BIONIC_PIN_OPEN="is not a directory"; return 0; }
  out="$(ls -ldLe "$1" 2>/dev/null)"
  [ -n "$out" ] || out="$(ls -ldL "$1" 2>/dev/null)"
  mode="${out%%$nl*}"
  case "$mode" in
    ?????????[tT]*) sticky=1 ;;
  esac
  case "$mode" in
    ?????w*|????????w*)
      if [ "${2:-}" = any ]; then _BIONIC_PIN_OPEN="is writable by group or others"; return 0
      elif [ -z "$sticky" ]; then _BIONIC_PIN_OPEN="is writable by group or others and has no sticky bit"; return 0
      fi ;;
  esac
  _bionic_pin_acl "$1" "$out"
  [ -z "$_BIONIC_PIN_ACL" ] || { _BIONIC_PIN_OPEN="carries an ACL letting $_BIONIC_PIN_ACL"; return 0; }
  owner="$(_bionic_pin_owner "$1")"
  _bionic_pin_trusted "$owner" || { _BIONIC_PIN_OPEN="is owned by uid ${owner:-unknown}, who is not $_BIONIC_PIN_TRUSTED_WHO"; return 0; }
  return 1
}
# The walk takes an absolute path only (bionic_interpreter_pin refuses a relative root, and a link's target is made
# absolute); a relative one is walked from `/`.
_bionic_pin_links() {
  local rest="$1" cur="" holder part target linkowner why=""
  [ "$2" -le 16 ] || { echo "${3:-$1} leads through more than 16 links"; return; }
  while [ -n "$rest" ] && [ -z "$why" ]; do
    part="${rest%%/*}"
    if [ "$part" = "$rest" ]; then rest=""; else rest="${rest#*/}"; fi
    [ -n "$part" ] || { [ -z "$cur" ] || cur="$cur/"; continue; }
    holder="${cur:-/}"
    cur="$cur/$part"
    if _bionic_pin_open "$holder"; then
      if [ -L "$cur" ]; then why="$cur is a symlink held in $holder, which $_BIONIC_PIN_OPEN"
      else why="$holder $_BIONIC_PIN_OPEN"
      fi
    elif [ -L "$cur" ]; then
      linkowner="$(_bionic_pin_owner "$cur" nofollow)"
      _bionic_pin_trusted "$linkowner" || why="$cur is a symlink owned by uid ${linkowner:-unknown}, who is not $_BIONIC_PIN_TRUSTED_WHO"
      if [ -z "$why" ]; then
        target="$(readlink "$cur")"
        case "$target" in /*) ;; *) target="$holder/$target" ;; esac
        why="$(_bionic_pin_links "$target" $(($2 + 1)) "${3:-$1}")"
      fi
    fi
  done
  [ -z "$why" ] || echo "$why"
}
_bionic_pin_parent() {
  local parent="${1%/*}" why=""
  [ -n "$parent" ] || parent="/"
  why="$(_bionic_pin_links "$parent" 0)"
  if [ -n "$why" ]; then echo "$why"
  elif _bionic_pin_open "$parent"; then echo "$parent $_BIONIC_PIN_OPEN"
  fi
}
_bionic_pin_entry() {
  local owner
  [ -e "$1" ] || [ -L "$1" ] || { echo "$1 does not exist"; return 0; }
  owner="$(_bionic_pin_owner "$1" nofollow)"
  [ "$owner" = "$UID" ] || echo "$1 is owned by uid ${owner:-unknown}, who is not you"
}
_bionic_pin_unmade() {
  _BIONIC_PIN_STEP="cannot make $1"; _BIONIC_PIN_CLASS="make-$2"
  [ ! -e "$1" ] && [ ! -L "$1" ] || _BIONIC_PIN_CLASS=race
}
_bionic_pin_hold() {
  _BIONIC_PIN_STEP=""; _BIONIC_PIN_MADE=""; _BIONIC_PIN_CLASS=""
  if [ ! -e "$1" ] && [ ! -L "$1" ]; then
    mkdir -m 0700 "$1" 2>/dev/null && _BIONIC_PIN_MADE=1 || { _bionic_pin_unmade "$1" "$2"; return 0; }
  fi
  _BIONIC_PIN_STEP="$(_bionic_pin_entry "$1")"
  [ -z "$_BIONIC_PIN_STEP" ] || { [ "$2" != root ] || _BIONIC_PIN_CLASS=entry; return 0; }
  [ ! -L "$1" ] || { _BIONIC_PIN_STEP="$1 is a symlink"; return 0; }
  _BIONIC_PIN_STEP="$(_bionic_pin_judge "$1")"
}
_BIONIC_PIN_WHY=""
_BIONIC_PIN_CLASS=""
bionic_interpreter_pin() {
  local root="${1:-}" dir phys why="" made_root="" made_dir=""
  local shown="${root//[[:cntrl:]]/?}"
  _BIONIC_PIN_CLASS=""
  [ -n "$root" ] || why="no root was given"
  [ -n "$why" ] || case "$root" in *[[:cntrl:]]*) why="$shown carries a control character" ;; /*) ;; *) why="$root is not an absolute path" ;; esac
  [ -n "$why" ] || why="$(_bionic_pin_parent "$root")"
  [ -z "$why" ] || [ -z "$root" ] || _BIONIC_PIN_CLASS=path
  dir="$root/pin"
  [ -n "$why" ] || { _bionic_pin_hold "$root" root; why="$_BIONIC_PIN_STEP"; made_root="$_BIONIC_PIN_MADE"; }
  [ -n "$why" ] || { _bionic_pin_hold "$dir" pin; why="$_BIONIC_PIN_STEP"; made_dir="$_BIONIC_PIN_MADE"; }
  [ -n "$why" ] || [ -L "$dir/bash" ] || ln -s /bin/bash "$dir/bash" 2>/dev/null
  [ -n "$why" ] || [ "$(readlink "$dir/bash" 2>/dev/null)" = "/bin/bash" ] \
    || why="$dir/bash is not a link to /bin/bash"
  [ -n "$why" ] || phys="$(cd -P -- "$dir" 2>/dev/null && pwd -P)" || why="$dir is not a directory"
  _BIONIC_PIN_WHY="$why"
  if [ -n "$why" ]; then
    [ -z "$made_dir" ] || rmdir "$dir" 2>/dev/null
    [ -z "$made_root" ] || { rmdir "$root" 2>/dev/null && _BIONIC_PIN_CLASS=entry; }
    echo "resolve-roots.sh: cannot build the interpreter pin under $shown — $why, so nothing is pinned" >&2
    return 1
  fi
  PATH="$phys:$PATH"
  export PATH
  BIONIC_TEST_INTERPRETER_PINNED=1
  export BIONIC_TEST_INTERPRETER_PINNED
}

# The remedy by the reason's class (_BIONIC_PIN_CLASS): removing the root helps only when this user owns it, the path to
# it was not the refusal, and no run of this user's is using it.
_bionic_pin_remedy() {
  case "$_BIONIC_PIN_CLASS" in
    path|make-root|entry) echo "set TMPDIR to an absolute directory only you can write, then run again" ;;
    race) echo "run again" ;;
    *) echo "remove $1 or set TMPDIR, then run again" ;;
  esac
}
# The hand-run path: the seam calls the function right after its re-exec unless the first PATH entry is already a pin
# (tested by the directory, not the marker, as the re-exec tests the interpreter). A refused pin stops the suite: it
# prints one line naming the pin's path and the reason, unsets the marker and exits 2, the runner's code for "nothing was run".
if [ "${0##*/}" != "run.sh" ] \
   && [ -x "/bin/bash" ] \
   && [ -f "$0" ] && [ -r "$0" ]; then
  if [ "${BASH:-}" != "/bin/bash" ]; then
    if [ "$(/bin/bash -c 'printf %s "$BASH"' 2>/dev/null)" = "/bin/bash" ]; then
      BIONIC_TEST_INTERPRETER_PINNED=1
      export BIONIC_TEST_INTERPRETER_PINNED
      exec /bin/bash "$0" "$@"
    else
      echo "resolve-roots.sh: /bin/bash does not report itself as /bin/bash — not re-executing, so this run is under ${BASH:-an unknown shell} and the pin is OFF" >&2
    fi
  elif [ "$(readlink "${PATH%%:*}/bash" 2>/dev/null)" != "/bin/bash" ]; then
    _bionic_pin_root="${TMPDIR:-/tmp}"
    _bionic_pin_root="${_bionic_pin_root%/}/bionic-interpreter-pin.${UID}"
    if ! bionic_interpreter_pin "$_bionic_pin_root" 2>/dev/null; then
      echo "resolve-roots.sh: no interpreter pin at ${_bionic_pin_root//[[:cntrl:]]/?} — ${_BIONIC_PIN_WHY}; $(_bionic_pin_remedy "$_bionic_pin_root")" >&2
      unset BIONIC_TEST_INTERPRETER_PINNED
      exit 2
    fi
    unset _bionic_pin_root
  fi
fi

_bionic_seam_repo="$(unset CDPATH; cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)" || {
  echo "resolve-roots.sh: cannot resolve repo root from ${BASH_SOURCE[0]}" >&2
  # shellcheck disable=SC2317  # reached when this file is executed, not sourced
  return 1 2>/dev/null || exit 1
}

# Locating is not reading: a suite reads a file under these roots only where it names, globs, copies or runs it.
BIONIC_HOOKS_DIR="${BIONIC_HOOKS_DIR:-${_bionic_seam_repo}/hooks}"
BIONIC_SKILLS_DIR="${BIONIC_SKILLS_DIR:-${_bionic_seam_repo}/skills}"
BIONIC_SCRIPTS_DIR="${BIONIC_SCRIPTS_DIR:-${_bionic_seam_repo}}"
export BIONIC_HOOKS_DIR BIONIC_SKILLS_DIR BIONIC_SCRIPTS_DIR

# The author's guard: under `1` an over-wide refusal line refuses the call instead of being cut. Every suite sources this
# seam, so it is on in a suite run alone and in tests/run.sh; payload/scripts/lib/refuse.sh is its only reader.
BIONIC_REFUSE_STRICT="${BIONIC_REFUSE_STRICT:-1}"; export BIONIC_REFUSE_STRICT

unset _bionic_seam_repo
