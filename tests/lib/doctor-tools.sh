# tests/lib/doctor-tools.sh — what the doctor suites share: the paths of the code under test and the toolbox.
#
#     . "$(dirname "$0")/lib/resolve-roots.sh"    # first, so BIONIC_SCRIPTS_DIR names the tree under test
#     . "$(dirname "$0")/lib/assert.sh"
#     . "$(dirname "$0")/lib/doctor-tools.sh"
#
# It defines REPO, PAYLOAD and DOCTOR_SH, and make_tool_dir; it runs nothing else.
#
# THE TOOL DIRECTORY IS THE FIXTURE'S, NOT THE MACHINE'S. doctor asks `command -v` about the `brew-dep` rows of
# BIONIC_DEP_TABLE, and six of them (node, gh, rg, uv, docker, aws) live off a stripped PATH, so under the ambient
# PATH the dependency roster a suite pins would shift with the machine that runs it; with `claude` off PATH four
# `mcp-server` rows turn `unknown`. So the fixture owns the set: every program doctor RUNS is symlinked from the real
# one, every program doctor only ASKS ABOUT is an inert stub answering `--version`, and a suite REPLACES PATH with the
# directory, never prepends it, so nothing ambient is reachable and `claude` is present or absent because the suite
# says so.

[ -n "${BIONIC_SCRIPTS_DIR:-}" ] || { echo "doctor-tools.sh: source tests/lib/resolve-roots.sh first" >&2; exit 1; }
REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
DOCTOR_SH="${PAYLOAD}/scripts/doctor.sh"

_TOOLS_REAL="bash sh env cat grep sed awk mkdir rm cp mv chmod stat readlink ls tr head tail
sort uniq wc cut jq mktemp find xargs shasum uname date touch diff cmp printf true false
sleep dirname basename realpath id ps df sysctl vm_stat git strings"
_TOOLS_STUB="node pnpm gh rg uv docker aws perl"

make_tool_dir() {  # <dir> <claude: yes|no> -> prints the reals it could NOT find
  local d="$1" want="$2" t p missing=""
  mkdir -p "$d"
  for t in $_TOOLS_REAL; do
    if p="$(command -v "$t" 2>/dev/null)"; then ln -sf "$p" "${d}/${t}"
    else missing="${missing}${missing:+ }${t}"; fi
  done
  for t in $_TOOLS_STUB; do
    printf '#!/bin/sh\ncase "$1" in --version) echo 1.0.0 ;; esac\nexit 0\n' > "${d}/${t}"
    chmod +x "${d}/${t}"
  done
  # A CLI THAT ANSWERS "no such thing" to the one question doctor asks it, `claude mcp get <name>`, as a real CLI
  # answers on a machine with no MCP server registered. Present-and-negative and absent are different renders, and
  # the second argument says which this directory gives.
  if [ "$want" = yes ]; then
    printf '#!/bin/sh\nexit 1\n' > "${d}/claude"; chmod +x "${d}/claude"
  else
    rm -f "${d}/claude"
  fi
  printf '%s' "$missing"
}
