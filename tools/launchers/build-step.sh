# tools/launchers/build-step.sh — obtains the pinned Bun, and builds bionic's program from the installed source. It
# loads nothing, because it runs where no program stands yet. Sourced, never executed. Bash 3.2.
#
#   build_place <plugin>            -> BUILD_PLACE, where its program stands or will stand
#   build_program <plugin> [again]  -> that, with the program there; `again` rebuilds one that does not run
#   build_obtain <plugin>           -> the pinned Bun, fetched on a yes read from stdin; 2 when nobody was there to ask
#
# <plugin> is the folder that holds ts/. A failure leaves one line in BUILD_WHY. Under the CLI's home:
#   bionic/bun/<version>/bun, bionic/program/<version>-<sum of ts/ and BUILD_FLAGS>/bionic
# A caller with a deadline may end build_program: a dead builder's lock is taken over.

BUILD_PLACE=""; BUILD_WHY=""
BUILD_TAKING_SEC=5   # seconds until a lock with no pid is a killed taker's
BUILD_WAIT_SEC=120   # seconds a caller waits

# The program starts in a person's project, whose .env and bunfig.toml are not bionic's.
BUILD_FLAGS="--no-env-file --config=/dev/null --compile --bytecode --format=esm --no-compile-autoload-dotenv --no-compile-autoload-bunfig --no-compile-autoload-tsconfig --no-compile-autoload-package-json"

_build_home() {  # -> _BUILD_HOME, absolute, since a build changes folder
  _BUILD_HOME="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-${HOME:+$HOME/.claude}}}"
  case "$_BUILD_HOME" in
    '') BUILD_WHY="there is no home folder to keep bionic's program in: HOME is empty"; return 1 ;;
    /*) ;;
    *) _BUILD_HOME="$PWD/$_BUILD_HOME" ;;
  esac
  _BUILD_HOME="$_BUILD_HOME/bionic"
}

_build_pin() {  # <plugin> [<system> <machine>] -> the version, and that machine's archive and sum or neither
  local a b c d IFS=$' \t\n'
  _BUILD_VERSION=""; _BUILD_ARCHIVE=""; _BUILD_SUM=""
  while read -r a b c d || [ -n "$a" ]; do
    case "$a" in
      ''|'#'*) ;;
      version) _BUILD_VERSION="$b" ;;
      *) if [ "$a $b" = "${2:-} ${3:-}" ]; then _BUILD_ARCHIVE="$c"; _BUILD_SUM="$d"; fi ;;
    esac
  done 2>/dev/null < "$1/ts/BUN"
  case "$_BUILD_VERSION" in
    ''|*[!0-9.]*) BUILD_WHY="$1/ts/BUN names no version of Bun: the plugin looks incomplete"; return 1 ;;
  esac
  _BUILD_BUN="$_BUILD_HOME/bun/$_BUILD_VERSION/bun"
}

_build_sha() {
  if command -v sha256sum >/dev/null 2>&1; then _BUILD_SHA="sha256sum"
  elif command -v shasum >/dev/null 2>&1; then _BUILD_SHA="shasum -a 256"
  else BUILD_WHY="neither sha256sum nor shasum is on this machine"; return 1; fi
}

build_place() {
  local line v="" sum IFS=$' \t\n'
  BUILD_PLACE=""; BUILD_WHY=""
  _build_home && _build_sha || return 1
  while read -r line || [ -n "$line" ]; do
    case "$line" in '"version":'*) v="${line#*:}"; v="${v#*\"}"; v="${v%%\"*}"; break ;; esac
  done 2>/dev/null < "$1/.claude-plugin/plugin.json"
  case "$v" in
    ''|*[!0-9A-Za-z.+-]*) BUILD_WHY="$1/.claude-plugin/plugin.json names no version: the plugin looks incomplete"; return 1 ;;
  esac
  # -L, since Bun follows a link. A file that cannot be read fails the whole sum.
  # shellcheck disable=SC2086
  sum="$(set -o pipefail; CDPATH="" cd "$1" 2>/dev/null && [ -f ts/main.ts ] &&
    { find -L ts -type f -exec $_BUILD_SHA {} + && printf '%s\n' "$BUILD_FLAGS"; } 2>/dev/null | LC_ALL=C sort | $_BUILD_SHA)" ||
    { BUILD_WHY="bionic's source at $1/ts cannot be read whole: the plugin looks incomplete"; return 1; }
  BUILD_PLACE="$_BUILD_HOME/program/$v-${sum%% *}/bionic"
}

build_program() {
  build_place "$1" || return 1
  [ -n "${2:-}" ] || [ ! -x "$BUILD_PLACE" ] || return 0
  _build_pin "$1" || return 1
  [ -x "$_BUILD_BUN" ] || { BUILD_WHY="Bun $_BUILD_VERSION is not at $_BUILD_BUN"; return 1; }
  BUILD_WHY="$(_build_under_lock "$1" "${2:-}")"
}

# An empty home and no caller's environment: BUN_OPTIONS, NODE_OPTIONS and a home's .bunfig.toml each change what Bun
# does. No stdin: a hook's holds the call.
_build_clean() {  # <work> <command>...
  local work="$1"; shift
  env -i HOME="$work" TMPDIR="$work" PATH=/usr/bin:/bin DO_NOT_TRACK=1 "$@" </dev/null
}

_build_under_lock() {  # <plugin> [again] -> BUILD_WHY printed, in a `$( )`
  local store="$_BUILD_HOME/program" lock pid work line place="$BUILD_PLACE" IFS=$' \t\n'
  lock="$store/.building"
  mkdir -p "$store" 2>/dev/null && [ -w "$store" ] || { printf '%s cannot be written' "$store"; return 1; }
  # Not $$: the caller may outlive this subshell.
  pid="$(exec /bin/sh -c 'echo "$PPID"')"
  _build_lock "$lock" "$pid" || { printf 'another build of the program has held %s for %s seconds' "$lock" "$BUILD_WAIT_SEC"; return 1; }
  # Not locals: those are gone when the trap runs.
  _BUILD_HELD="$lock"; _BUILD_HOLDER="$pid"
  trap '_build_drop "$_BUILD_HELD" "$_BUILD_HOLDER"' EXIT
  trap 'exit 1' HUP INT TERM
  rm -rf "$lock".gone.*
  [ -n "$2" ] || [ ! -x "$place" ] || return 0

  # Named by pid: a Bun that outlived its killed builder still writes to that builder's folder.
  work="$lock/$pid"
  mkdir "$work" || return 1
  # shellcheck disable=SC2086
  if ! ( CDPATH="" cd "$1" && _build_clean "$work" "$_BUILD_BUN" build $BUILD_FLAGS ts/main.ts --outfile "$work/bionic" ) > "$work/log" 2>&1 ||
     [ ! -x "$work/bionic" ]; then
    while IFS= read -r line; do case "$line" in *error*) break ;; esac; done < "$work/log"
    printf "bionic's program did not build: %s" "${line:-Bun said nothing of why}"
    return 1
  fi
  build_place "$1" || :
  [ "$BUILD_PLACE" = "$place" ] || { printf "bionic's source at %s/ts changed while it was built" "$1"; return 1; }
  # By rename: a door finds all of it or none.
  mkdir -p "${place%/*}" && mv -f "$work/bionic" "$place" || { printf '%s cannot be written' "$place"; return 1; }
  line="${place%/*}"; _build_sweep "$store" "${line##*/}"
}

# Removes the others built over a day ago. The store must be named whole, so an empty name removes nothing. A dot
# begins a lock's name.
_build_sweep() {  # <store> <own name>
  case "${1:-}" in /*/bionic/program) [ -n "${2:-}" ] || return 0 ;; *) return 0 ;; esac
  find "$1" -mindepth 1 -maxdepth 1 -type d ! -name '.*' ! -name "$2" -mmin +1440 -exec rm -rf {} + 2>/dev/null || :
}

# The lock is a folder, made by one mkdir, with its holder's pid and start: a reused pid holds nothing.

_build_since() {  # <pid> -> its start
  local s IFS=$' \t\n'
  s="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$1" 2>/dev/null)"
  # shellcheck disable=SC2086
  set -- $s
  printf '%s' "$*"
}

_build_old() {  # <folder> -> rc 0 past BUILD_TAKING_SEC
  local m
  m="$(stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null)"
  case "$m" in ''|*[!0-9]*) return 1 ;; esac
  [ $(( $(date +%s) - m )) -gt "$BUILD_TAKING_SEC" ]
}

_build_stale() {  # <lock> -> rc 0 when its holder is dead
  local p="" s="" now
  { read -r p < "$1/pid"; } 2>/dev/null
  case "$p" in ''|*[!0-9]*) _build_old "$1"; return ;; esac
  kill -0 "$p" 2>/dev/null || return 0
  { IFS= read -r s < "$1/since"; } 2>/dev/null
  [ -n "$s" ] || return 1
  now="$(_build_since "$p")"
  [ -n "$now" ] && [ "$now" != "$s" ]
}

_build_remove() {  # <lock> <own pid>; by rename, so none sees half of it
  mv "$1" "$1.gone.$2" 2>/dev/null && rm -rf "$1.gone.$2"
}

# One caller at a time judges again and removes, under `<lock>.over`, so none removes the lock a faster one has just
# taken. Should a killed caller's `.over` let two through, both build, each in its own folder.
_build_take_over() {  # <lock> <own pid> -> rc 0 when this call removed a stale lock
  local rc=1
  _build_stale "$1" || return 1
  if ! mkdir "$1.over" 2>/dev/null; then
    ! _build_old "$1.over" || rmdir "$1.over" 2>/dev/null
    return 1
  fi
  ! _build_stale "$1" || { _build_remove "$1" "$2"; rc=0; }
  rmdir "$1.over" 2>/dev/null
  return "$rc"
}

_build_lock() {  # <lock> <own pid> -> rc 1 when another still holds it after BUILD_WAIT_SEC
  local since end=$((SECONDS + BUILD_WAIT_SEC))
  since="$(_build_since "$2")"
  while ! mkdir "$1" 2>/dev/null; do
    _build_take_over "$1" "$2" && continue
    [ "$SECONDS" -lt "$end" ] || return 1
    sleep 0.1
  done
  # The start before the pid: whoever reads the pid finds it.
  [ -z "$since" ] || printf '%s\n' "$since" > "$1/since"
  printf '%s\n' "$2" > "$1/pid"
}

_build_drop() {  # <lock> <own pid>
  local p=""
  { read -r p < "$1/pid"; } 2>/dev/null
  [ "$p" != "$2" ] || _build_remove "$1" "$2"
}

_build_bun_runs() {  # <bun> -> rc 0 when it answers its version
  [ -x "$1" ] && [ "$(_build_clean /var/empty "$1" --version 2>/dev/null)" = "$_BUILD_VERSION" ]
}

build_obtain() {
  local system machine tool answer=""
  BUILD_WHY=""
  system="$(uname -s)"; machine="$(uname -m)"
  _build_home && _build_sha && _build_pin "$1" "$system" "$machine" || return 1
  ! _build_bun_runs "$_BUILD_BUN" || return 0
  [ -n "$_BUILD_ARCHIVE" ] && [ -n "$_BUILD_SUM" ] ||
    { BUILD_WHY="$1/ts/BUN names no Bun for this machine, $system $machine"; return 1; }
  for tool in curl unzip; do
    command -v "$tool" >/dev/null 2>&1 || { BUILD_WHY="$tool is not on this machine, and fetching Bun needs it"; return 1; }
  done
  printf "Fetch Bun %s from github.com/oven-sh/bun into %s? bionic builds its program with it. [y/N] " "$_BUILD_VERSION" "${_BUILD_BUN%/*}"
  IFS= read -r answer || { echo ""; BUILD_WHY="not asked: nobody was there to say yes to fetching Bun $_BUILD_VERSION"; return 2; }
  echo ""
  case "$answer" in y|Y|yes|YES|Yes) ;; *) BUILD_WHY="declined: Bun $_BUILD_VERSION was not fetched"; return 1 ;; esac
  BUILD_WHY="$(_build_fetch)"
}

_build_fetch() {  # -> BUILD_WHY printed, in a `$( )`
  local dir="${_BUILD_BUN%/*}" pid work said sum left IFS=$' \t\n'
  pid="$(exec /bin/sh -c 'echo "$PPID"')"
  work="$_BUILD_HOME/bun/.new.$pid"
  for left in "$_BUILD_HOME/bun"/.new.*; do kill -0 "${left##*.}" 2>/dev/null || rm -rf "$left"; done
  _BUILD_FETCHED="$work"
  trap 'rm -rf "$_BUILD_FETCHED"' EXIT
  trap 'exit 1' HUP INT TERM
  mkdir -p "$work" 2>/dev/null || { printf '%s cannot be written' "$_BUILD_HOME/bun"; return 1; }
  said="$(curl -fsSL --proto =https --connect-timeout 20 --speed-limit 1000 --speed-time 60 -o "$work/zip" \
    "https://github.com/oven-sh/bun/releases/download/bun-v$_BUILD_VERSION/$_BUILD_ARCHIVE.zip" 2>&1)" ||
    { printf 'Bun could not be fetched: %s' "${said##*$'\n'}"; return 1; }
  sum="$($_BUILD_SHA "$work/zip" 2>/dev/null)"
  [ "${sum%% *}" = "$_BUILD_SUM" ] ||
    { printf "what was fetched is not Bun's published archive: its sum is %s, not %s" "${sum%% *}" "$_BUILD_SUM"; return 1; }
  unzip -p "$work/zip" "$_BUILD_ARCHIVE/bun" > "$work/bun" 2>/dev/null && chmod 755 "$work/bun" && _build_bun_runs "$work/bun" ||
    { printf 'the Bun that was fetched does not run on this machine'; return 1; }
  mkdir -p "$dir" && mv -f "$work/bun" "$dir/bun" || { printf '%s cannot be written' "$dir"; return 1; }
}
