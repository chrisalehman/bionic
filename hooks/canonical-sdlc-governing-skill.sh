#!/bin/bash
# GOVERNING-SKILL GATE: Blocks Write and Edit to canonical-sdlc artifact
# files that lack the required governing-skill frontmatter.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# Scope: files under <docs-root>/{specs,plans,adrs,incidents}/ matching
#   *.plan.md | *.spec.md | *.requirements.md | adr-*.md | continuation*.md
# Other files there pass. *.requirements.md has the frontmatter contract of *.spec.md, not
# the spec's design rule.
#
# Required frontmatter block at the top of the file:
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
#   ---
#   governing-skill: superpowers:writing-plans
#   sdlc-step: 3
#   epic: epic-02-checkout
#   wave: wave-01-checkout-refactor
#   canonical_sdlc_version: 15
#   intent: build
#   rigor: double
#   scale: wave
#   ---
#
# Exit 2 blocks the tool call. Registered once in hooks/hooks.json, for the main thread and
# agent contexts alike; the session's engagement under the artifact's own root scopes it.

set -u

BIONIC_INPUT=$(cat)
TOOL=$(echo "$BIONIC_INPUT" | jq -r '.tool_name // empty')

# Two events. PreToolUse is the wall. PostToolUse|Write is the bind arm: a run's plan does
# not exist before the tool runs, so `bind_plan`, which binds only a member of the open-run
# set, can bind it only after. An absent event reads as the wall.
EVENT=$(echo "$BIONIC_INPUT" | jq -r '.hook_event_name // empty')

# Only Write and Edit need checking. Other tools pass through.
case "$TOOL" in
  Write|Edit) ;;
  *) exit 0 ;;
esac

FILE_PATH=$(echo "$BIONIC_INPUT" | jq -r '.tool_input.file_path // empty')
if [ -z "$FILE_PATH" ]; then
  exit 0
fi

# Is the path under a canonical-sdlc artifact directory AND does the
# basename match an enforced extension? Both must be true.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# The project root is lib/root.sh's `project_root`: the nearest ancestor of the target
# holding a real `.bionic/`, a linked worktree mapped onto its main repository first, so
# every worktree of a repo resolves to one `.bionic/` tree. The docs root is <root>/.bionic/
# docs/ unless <root>/.bionic/config.yaml sets `docs-root:`.

# Paths are compared in physical form: git answers with the physical root, while FILE_PATH
# is the path the session used, so a project reached through a symlink (macOS /tmp and /var
# are links) would otherwise be false-blocked.
#
# `.` and `..` are folded lexically first (lib/root.sh `path_normal`, as
# hooks/dispatch-preflight.sh does), since the climb below resolves only the existing prefix
# and the Write tool creates missing parents: an unfolded `nonexistent/../..` could reach
# outside the repository. root.sh is loaded by the time this runs.
fold_dots() {  # $1=path → `.` and `..` folded lexically, absolute
  case "$1" in
    /*) path_normal "$1" ;;
    *)  path_normal "$(pwd)/$1" ;;
  esac
  printf '%s\n' "$PATH_NORMAL"
}

physicalize() {  # $1=absolute path (need not exist) → folded, ancestors resolved
  local d rest p folded
  folded=$(fold_dots "$1")
  d=$(dirname "$folded")
  rest=$(basename "$folded")
  while [ ! -d "$d" ] && [ "$d" != "/" ] && [ "$d" != "." ] && [ -n "$d" ]; do
    rest="$(basename "$d")/$rest"
    d=$(dirname "$d")
  done
  if p=$(cd "$d" 2>/dev/null && pwd -P); then
    printf '%s/%s\n' "${p%/}" "$rest"
  else
    # Fail open, but with the folded spelling: the raw one is the bypass the fold closes.
    printf '%s\n' "$folded"
  fi
}


# ---------- the library ----------
#
# FAIL CLOSED: a wall that cannot read its library cannot say a write is safe. The refusal
# names /bionic:doctor. On PostToolUse exit 2 only shows the refusal to the model.
BIONIC_LIB_WANT="context.sh refuse.sh root.sh run.sh session.sh binding.sh plan-read.sh units.sh write-gate.sh seal.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_closed "canonical-sdlc-governing-skill"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/refuse.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# binding.sh after run.sh, which owns the marker path and the open-run set.
# shellcheck source=/dev/null
. "$BIONIC_LIB/binding.sh"
# The one parser of a plan's header, headings and tables: every read of the artifact goes
# through it.
# shellcheck source=/dev/null
. "$BIONIC_LIB/plan-read.sh"
# The one reader of `## Tasks`: the Step-3 wall prints `units_validate`'s lines back.
# shellcheck source=/dev/null
. "$BIONIC_LIB/units.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/write-gate.sh"
# The after-arm seals the plan a Write or Edit left, so the commit gate can tell a plan the
# tool wrote from one changed around it.
# shellcheck source=/dev/null
. "$BIONIC_LIB/seal.sh"

# _gs_refuse <key> [<fact>...] — refuse in lib/write-gate.sh's words, for this artifact.
_gs_refuse() { write_gate_refuse "$1" "$BASENAME" "$FILE_PATH" "${@:2}"; }

# The context, in one call: it adopts the payload read above and shape-guards the session
# id. The root is not taken from it: every clause below asks whether the FILE belongs to an
# engaged project, so engagement is asked against the artifact's own root.
bionic_context 2>/dev/null || exit 0

# ---------- THE MEMORY-STORE ARM ----------
#
# The Write/Edit half of `wall_memory_store` (payload/scripts/lib/walls.sh), in its words:
# an engaged session never writes `${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}/
# projects/*/memory`. Above the artifact-root guard, on the session's engagement: the store
# sits in no project. PreToolUse only. Screened on `memory`, then folded so `..` cannot
# walk around the comparison.
if [ "$EVENT" != "PostToolUse" ] && [ "$BIONIC_ENGAGED" = 1 ]; then
  case "$FILE_PATH" in
    *memory*)
      GS_MEM_ROOT="${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}}"
      case "$GS_MEM_ROOT" in
        '~'|'~/'*)             GS_MEM_ROOT="${HOME:-}${GS_MEM_ROOT#\~}" ;;
        '$HOME'|'$HOME/'*)     GS_MEM_ROOT="${HOME:-}${GS_MEM_ROOT#\$HOME}" ;;
        '${HOME}'|'${HOME}/'*) GS_MEM_ROOT="${HOME:-}${GS_MEM_ROOT#\$\{HOME\}}" ;;
      esac
      GS_MEM_PATH="$FILE_PATH"
      case "$GS_MEM_PATH" in '~/'*) GS_MEM_PATH="${HOME:-}${GS_MEM_PATH#\~}" ;; esac
      GS_MEM_PATH=$(fold_dots "$GS_MEM_PATH")
      GS_MEM_PROJECTS="${GS_MEM_ROOT%/}/projects"
      case "$GS_MEM_PATH" in
        "$GS_MEM_PROJECTS"/*/memory|"$GS_MEM_PROJECTS"/*/memory/*)
          write_gate_refuse memory "" "$FILE_PATH" "$TOOL" "$GS_MEM_PATH" "$GS_MEM_PROJECTS" ;;
      esac
      ;;
  esac
fi

# ---------- THE SEAL'S HOME ----------
#
# The Write/Edit half of the shell wall's refusal (hooks/bash-walls.sh), in its words, for
# every session: `<common git dir>/bionic-seal/` changes only by the tool's own library code.
# Screened on the home's name, then folded and resolved where it lies (lib/grant.sh).
if [ "$EVENT" != "PostToolUse" ]; then
  case "$FILE_PATH" in
    *"$SEAL_HOME_NAME"*)
      # shellcheck source=/dev/null
      if seal_binding_warm "$BIONIC_ROOT" 2>/dev/null && . "$BIONIC_LIB/grant.sh" 2>/dev/null \
         && write_gate_in_seal_home "$_SB_COMMON/$SEAL_HOME_NAME" W "$(grant_resolve "$(fold_dots "$FILE_PATH")")"; then
        write_gate_refuse seal-home "" "$FILE_PATH" "$TOOL" "$FILE_PATH" "$_SB_COMMON/$SEAL_HOME_NAME"
      fi ;;
  esac
fi

PROJECT_ROOT_FROM_PATH=$(project_root "$(dirname "$FILE_PATH")")
if [ -z "$PROJECT_ROOT_FROM_PATH" ]; then
  # Unreachable: project_root always answers.
  exit 0
fi

# The `log_finding` values (lib/root.sh) for this hook, declared above the bind arm, which
# reports findings too. The root is a variable because the bind arm files under the root
# the session engaged under. Findings are log-only, never blocking, every read fail-open.
# [INSTRUMENT]
BIONIC_FINDING_CHANNEL="governing-skill"
BIONIC_FINDING_SUBJECT="$FILE_PATH"
GS_FINDING_ROOT="$PROJECT_ROOT_FROM_PATH"
bionic_finding_root() { printf '%s' "$GS_FINDING_ROOT"; }

# ---------- THE ENGAGEMENT GUARD: is this session bionic's at all? ----------
#
# Nothing applies until the canonical-sdlc skill is invoked, which writes
# `.bionic/tmp/engaged-<sid>.state`. Asked under the artifact's root, the root every clause
# below uses. Every unreadable state reads as not engaged. It scopes every event but the
# bind arm, which asks of the session's own root. The line stays at column zero, where the
# cross-gate roster looks for it.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
if [ "$EVENT" != "PostToolUse" ]; then
engaged_session "$PROJECT_ROOT_FROM_PATH" "$BIONIC_SID" || exit 0
fi

# ---------- THE BIND ARM: a new run's plan claims the session that wrote it ----------
#
# PostToolUse only. The tool has run, so the arm cannot block: every path leaves through
# `exit 0`, prints no decision JSON, and changes at most the session's own marker and the
# plan's seal. The first Write of a plan is the act that creates a run, so that is when a
# session binds; a Write of another run's plan rebinds without asking. What makes a file a
# plan is `open_runs`'s rule alone, through `bind_plan`.
#
# Every decline says why through `log_finding`, on stderr and in the audit file. A Write
# that is no bionic artifact leaves in silence; an unengaged session hears only about a
# plan under its own project's docs root, and nothing is written for it.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]

# gs_bind_fold <physicalized target> <engaged root> -> the target re-rooted onto <engaged
# root>, or exit 1 when it does not belong to a linked worktree of that root.
#
# A worktree's `.bionic/` is its own tree (gitignored, never checked out), so a plan written
# through a linked worktree of the engaged root would otherwise go unbound. Only when the
# re-rooted file exists: a worktree that is a project of its own folds onto nothing.
gs_bind_fold() {
  local t="$1" root="$2" dir common main top rel
  case "$t" in */*) dir="${t%/*}" ;; *) return 1 ;; esac
  while [ ! -d "$dir" ] && [ -n "$dir" ] && [ "$dir" != "/" ]; do
    case "$dir" in */*) dir="${dir%/*}" ;; *) dir="" ;; esac
  done
  [ -d "$dir" ] || return 1
  common="$(git_common_dir "$dir")" || return 1
  main=$(cd "$common/.." 2>/dev/null && pwd -P) || return 1
  [ "$main" = "$root" ] || return 1
  top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 1
  top=$(cd "$top" 2>/dev/null && pwd -P) || return 1
  [ "$top" != "$main" ] || return 1
  rel="${t#"$top"/}"
  [ "$rel" != "$t" ] || return 1
  [ -f "$root/$rel" ] || return 1
  printf '%s/%s\n' "$root" "$rel"
}

# gs_bind_decline <the guard, in words> — the one way this arm reports a decline, for every
# exit but the unengaged one: `canonical-sdlc [bind]: <guard>` on stderr and a line in the
# audit file under $HOME.
gs_bind_decline() { log_finding "bind" "$1"; }

# gs_bind_decline_unengaged <the guard, in words> — the unengaged session's one decline:
# `log_finding`'s stderr line, byte for byte, without its journal write, since a session
# that never invoked the skill gave no consent to a durable write.
gs_bind_decline_unengaged() { echo "canonical-sdlc [bind]: $1" >&2; }

# gs_seal_plan — seal the plan this Write or Edit left on disk (lib/seal.sh `seal_write --vouch
# plan`), and say so only when the seal could not be made.
#
# The after-arm is the only place a plan is sealed: it runs only for a tool call admitted and
# succeeded, so bytes never written are never sealed. The file is sealed only when it is the
# bytes the before-arm's note holds (gs_owe_plan); a hand line in the window stays a change.
# Only the plan of an open run with its log (`run_open`, `reader_log`); any other seal would
# be a stray. The caller exits 0 whatever this answers: a held lock leaves the note standing,
# an unwritable home costs a changed reading at the next commit, and a plan in no repository
# is not worth a line.
gs_seal_plan() {
  local log rc=0
  [ -f "$GS_BIND_TARGET" ] || return 0
  run_open "$GS_BIND_TARGET" 2>/dev/null || return 0
  _run_reader 2>/dev/null && log="$(reader_log "$GS_BIND_TARGET" 2>/dev/null)" || return 0
  SEAL_WAS=""
  seal_write --vouch plan "$GS_BIND_TARGET" "$log" >/dev/null 2>&1 || rc=$?
  case "$rc" in
    0|1) ;;
    *) [ "$SEAL_WAS" = nohome ] \
         || log_finding "seal" "the plan is not sealed (seal_write exit $rc) — $GS_BIND_TARGET" ;;
  esac
  return 0
}

# gs_owe_plan — at the before-arm's admit of a plan write, tell the seal the digest of the
# exact bytes the tool is about to write (lib/seal.sh `seal_owe_plan`), so a check between
# the write and the after-arm reads them as owed, not as a change around the tool.
#
# The bytes, before any normalization: a Write's content as posted, an Edit's replacement
# applied. Any other text, a hand change or a write a later hook refused, is still caught.
# Only a plan a seal already stands for is told. Nothing here can refuse the write.
gs_owe_plan() {
  local sum
  case "$FILE_PATH" in */plans/*|*/incidents/*) ;; *) return 0 ;; esac
  seal_stands "$FILE_PATH" 2>/dev/null || return 0
  case "$TOOL:$EDIT_APPLIED" in
    Write:*) sum="$(set -o pipefail; printf '%s' "$BIONIC_INPUT" | jq -j '.tool_input.content' 2>/dev/null | cksum)" || return 0 ;;
    Edit:1)  sum="$(printf '%s' "$GS_EDIT_BODY" | cksum)" ;;
    *)       return 0 ;;
  esac
  seal_owe_plan "$FILE_PATH" "$sum" 2>/dev/null || :
}

if [ "$EVENT" = "PostToolUse" ]; then
  # Write and Edit both reach this arm and both are sealed; only a Write creates a run, so
  # only a Write binds.

  # ---------- THE ROOT THIS ARM TRUSTS ----------
  #
  # The session's: it engaged under exactly one root, where its marker is. The walk from the
  # artifact can land elsewhere (a linked worktree remaps to its main repository). The
  # artifact's root is the second rung, since the cwd ladder can end at the hook's own `pwd`.
  GS_BIND_ROOT=""
  if engaged_session "$BIONIC_ROOT" "$BIONIC_SID"; then
    GS_BIND_ROOT="$BIONIC_ROOT"
  elif engaged_session "$PROJECT_ROOT_FROM_PATH" "$BIONIC_SID"; then
    GS_BIND_ROOT="$PROJECT_ROOT_FROM_PATH"
  fi
  # The root every sentence below names and the journal files under: the engaged one, else
  # the project the artifact fell in.
  GS_BIND_SAY_ROOT="${GS_BIND_ROOT:-$PROJECT_ROOT_FROM_PATH}"
  GS_FINDING_ROOT="$GS_BIND_SAY_ROOT"

  # Both sides physicalized, as the wall below does.
  GS_BIND_TARGET=$(physicalize "$FILE_PATH")
  GS_BIND_DOCS=$(physicalize "$(docs_root "$GS_BIND_SAY_ROOT")")
  GS_BIND_DEFAULT=$(physicalize "$GS_BIND_SAY_ROOT/.bionic/docs")
  GS_BIND_FOLDED=""
  if [ -n "$GS_BIND_ROOT" ]; then
    case "$GS_BIND_TARGET" in
      "$GS_BIND_DOCS"/*) ;;
      *) GS_BIND_FOLDED=$(gs_bind_fold "$GS_BIND_TARGET" "$GS_BIND_ROOT") \
           && GS_BIND_TARGET="$GS_BIND_FOLDED" ;;
    esac
  fi

  # ---------- IS THIS WRITE A PLAN AT ALL? ----------
  #
  #   run      a plan or an incident of the root this arm speaks about: the only shape that
  #            can become a binding
  #   docs     under that root's docs tree, neither a plan nor an incident
  #   default  under `<root>/.bionic/docs` while `docs-root:` points elsewhere
  #   foreign  a plan path of some other root's docs tree
  #   other    not a bionic artifact: nothing is said
  GS_BIND_SHAPE=other
  case "$GS_BIND_TARGET" in
    "$GS_BIND_DOCS"/plans/*|"$GS_BIND_DOCS"/incidents/*) GS_BIND_SHAPE=run ;;
    "$GS_BIND_DOCS"/*)                                   GS_BIND_SHAPE=docs ;;
    "$GS_BIND_DEFAULT"/*)                                GS_BIND_SHAPE=default ;;
    */docs/plans/*|*/docs/incidents/*)                   GS_BIND_SHAPE=foreign ;;
  esac
  [ "$GS_BIND_SHAPE" = other ] && exit 0

  # An unengaged session is told only that a plan it wrote here bound nothing, on stderr,
  # with no durable write, and nothing is sealed.
  if [ -z "$GS_BIND_ROOT" ]; then
    [ "$TOOL" = Write ] && [ "$GS_BIND_SHAPE" = run ] \
      && gs_bind_decline_unengaged "engagement absent under $GS_BIND_SAY_ROOT"
    exit 0
  fi

  # The seal comes before every bind decline, which decides whether a session moves, not
  # whether the plan changed. A folded target is never sealed: the tool wrote the tree's
  # copy, not the root's plan.
  [ "$GS_BIND_SHAPE" = run ] && [ -z "$GS_BIND_FOLDED" ] && gs_seal_plan

  # An Edit never binds, and from here on is silent: an edited plan is no diagnostic.
  [ "$TOOL" = "Write" ] || exit 0

  case "$GS_BIND_SHAPE" in
    docs)
      gs_bind_decline "not under plans/ or incidents/ of $GS_BIND_DOCS"
      exit 0 ;;
    default)
      gs_bind_decline "the engaged root's docs root is $GS_BIND_DOCS, not $GS_BIND_DEFAULT"
      exit 0 ;;
    foreign)
      gs_bind_decline "outside the engaged root $GS_BIND_ROOT"
      exit 0 ;;
  esac

  # A dispatched agent's write never moves its dispatcher's binding. An agent payload
  # carries `agent_id` beside the dispatching session's `session_id`, so without this a
  # subagent drafting a plan would rebind the live orchestrator and redirect its gates.
  case "$(echo "$BIONIC_INPUT" | jq -r '.agent_id // empty' 2>/dev/null)" in
    ?*) gs_bind_decline "a dispatched agent's write never rebinds its dispatcher"
        exit 0 ;;
  esac

  # A Write that overwrote a file is not a new run: Claude Code reports `create` or `update`
  # in `tool_response.type`. An absent field binds, the harmless direction.
  case "$(echo "$BIONIC_INPUT" | jq -r '.tool_response.type // empty' 2>/dev/null)" in
    update) gs_bind_decline "the write updated an existing file (tool_response.type=update)"
            exit 0 ;;
  esac

  # Tested on the path the payload named, not the folded one: did the tool write it?
  if [ ! -f "$FILE_PATH" ]; then
    gs_bind_decline "the written file is not on disk"
    exit 0
  fi

  GS_BIND_RC=0
  # `write` is this act's word in the run's bind event, appended by `bind_plan` beside the marker.
  bind_plan "$GS_BIND_ROOT" "$BIONIC_SID" "$GS_BIND_TARGET" write || GS_BIND_RC=$?
  if [ "$GS_BIND_RC" -eq 0 ]; then
    echo "governing-skill: session bound to $GS_BIND_TARGET" >&2
  else
    # The library names the refusal in `BIND_REFUSAL`; `:-` keeps an older library from
    # failing under `set -u`.
    gs_bind_decline "${BIND_REFUSAL:-refused} — $GS_BIND_TARGET under $GS_BIND_ROOT"
  fi
  exit 0
fi


# ---------- THE SESSION'S RUN ----------
#
# `session_run` answers per session and says how it resolved. The verdict is announced on
# stderr: an unbound session is told it fell back to the newest plan, a session whose bound
# plan closed is told so, not handed another run. Nothing here blocks.
GS_RUN=$(session_run "$PROJECT_ROOT_FROM_PATH" "$BIONIC_SID" 2>/dev/null) || :
case "$GS_RUN" in
  fallback\ *)
    echo "governing-skill: run resolved by newest-plan fallback (session unbound) — ${GS_RUN#fallback }" >&2 ;;
  bound-closed\ *)
    # A binding is a commitment: a closed run is not re-scanned, or its session would be
    # handed somebody else's.
    echo "governing-skill: bound plan closed — ${GS_RUN#bound-closed }; this session has no open run" >&2 ;;
  bound-unreadable\ *)
    # Named, never "no open run". Announced only; the commit gate carries the refusal.
    echo "governing-skill: bound plan unreadable — ${GS_RUN#bound-unreadable }" >&2 ;;
esac

# ---------- WHAT ARMS THIS WALL ----------
#
# Engagement under the artifact's own root, and nothing else. The run verdict decides
# nothing here: a wave's plan is written at Step 3 before its run exists, so the frontmatter
# contract binds before there is a run to scope by. A write in a repository this session
# never engaged in left at the guard.

DOCS_ROOT=$(docs_root "$PROJECT_ROOT_FROM_PATH")


BASENAME=$(basename "$FILE_PATH")
ENFORCE=0
case "$BASENAME" in
  *.plan.md|*.spec.md|*.requirements.md|continuation*.md) ENFORCE=1 ;;
  adr-*.md) ENFORCE=1 ;;
esac

# ---------- misplacement blocks; absence never does ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
#   IN_SCOPE        — inside one of the four enforced subdirectories, so the full
#                     frontmatter contract applies.
#   UNDER_DOCS_ROOT — inside the docs root at all (spikes/, record/ too), so the file is
#                     placed.
# An artifact declaring canonical-sdlc frontmatter outside the docs root is refused. The docs
# root is computed, so a project with no `.bionic/` yet still has one and its first artifact
# passes. FILE_PATH itself stays as the session spelled it, for the messages.
FILE_PATH_MATCH=$(physicalize "$FILE_PATH")
DOCS_ROOT_MATCH=$(physicalize "$DOCS_ROOT")

# ---------- pinned-root wall ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# PINNED_BIONIC is the project's one `.bionic` tree. TARGET_BIONIC is the deepest `.bionic`
# segment the write's own path names (`%`, the longest prefix kept), the tree it lands in: a
# linked worktree's copy or a stray nested `.bionic` is another tree and is refused, naming
# where to write instead.
PINNED_BIONIC="$PROJECT_ROOT_FROM_PATH/.bionic"
case "$FILE_PATH_MATCH" in
  */.bionic/*) TARGET_BIONIC="${FILE_PATH_MATCH%/.bionic/*}/.bionic" ;;
  */.bionic)   TARGET_BIONIC="$FILE_PATH_MATCH" ;;
  *)           TARGET_BIONIC="" ;;
esac

IN_SCOPE=0
case "$FILE_PATH_MATCH" in
  "$DOCS_ROOT_MATCH"/specs/*|"$DOCS_ROOT_MATCH"/plans/*|"$DOCS_ROOT_MATCH"/adrs/*|"$DOCS_ROOT_MATCH"/incidents/*) IN_SCOPE=1 ;;
esac
UNDER_DOCS_ROOT=0
case "$FILE_PATH_MATCH" in
  "$DOCS_ROOT_MATCH"/*) UNDER_DOCS_ROOT=1 ;;
esac

# Placed, and either not in an enforced subdirectory or not an enforced name: nothing to check.
if [ "$UNDER_DOCS_ROOT" -eq 1 ] && { [ "$IN_SCOPE" -eq 0 ] || [ "$ENFORCE" -eq 0 ]; }; then
  exit 0
fi

# The content that will exist after the tool runs.
# - Write: the posted `content`.
# - Edit: the file with `old_string` replaced by `new_string`, every occurrence under
#   `replace_all`, so an Edit that breaks an artifact is refused and one that repairs it is
#   admitted.
# - An Edit the hook cannot apply (`old_string` absent, or repeated without `replace_all`)
#   leaves `CONTENT` as the file stands and `EDIT_APPLIED=0`: the tool will fail on it, and
#   a wall must not refuse what it did not observe.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# The splice is one literal jq pass over the file on disk (`_gs_edit_project`): no pattern
# or replacement syntax, so `&`, `\` and newlines survive on every bash, and the shell's
# offset-by-length cost on a large plan cannot push the hook past its 10 s timeout, where it
# fails open. The split's length is the occurrence count: 1 absent, 2 unique.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh §SPLICE]
# [WALL: tests/hook-timeout.test.sh]
#
# `--rawfile` reads the file whole, trailing newlines included, as the tool does. The applied
# flag rides as the output's last byte, so no substitution eats a body's trailing newlines.
_gs_edit_project() {  # <file> -> sets CONTENT and EDIT_APPLIED
  local _gs_out
  _gs_out=$(printf '%s' "$BIONIC_INPUT" | jq -j --rawfile c "$1" '
    (.tool_input.old_string // "") as $o
    | (.tool_input.new_string // "") as $n
    | ((.tool_input.replace_all // false) | tostring) as $all
    | (if $o == "" then [$c] else ($c | split($o)) end) as $p
    | if ($p | length) > 1 and ($all == "true" or ($p | length) == 2)
      then ($p | join($n)) + "1"
      else $c + "0"
      end' 2>/dev/null) || _gs_out=""
  case "$_gs_out" in
    *1) EDIT_APPLIED=1 ;;
    *)  EDIT_APPLIED=0 ;;
  esac
  CONTENT="${_gs_out%?}"
  # The bytes the tool will write, before the normalization below: gs_owe_plan's digest.
  GS_EDIT_BODY="$CONTENT"
}

CONTENT=""
EDIT_APPLIED=0
GS_EDIT_BODY=""
if [ "$TOOL" = "Write" ]; then
  CONTENT=$(echo "$BIONIC_INPUT" | jq -r '.tool_input.content // empty')
else
  if [ -f "$FILE_PATH" ]; then
    if [ "$IN_SCOPE" -eq 1 ]; then
      if [ "$TOOL" = "Edit" ]; then
        _gs_edit_project "$FILE_PATH"
      else
        CONTENT=$(cat "$FILE_PATH")
      fi
    else
      # Misplacement probe only, reached on every Edit in the project: the leading
      # frontmatter is all it reads, so a head. A truncated read can only print more.
      CONTENT=$(head -c 8192 "$FILE_PATH")
    fi
  fi
fi

# Line endings to plain \n before any parse, every one line-anchored: a trailing \r goes and
# a lone \r (CR-only files) becomes a newline. Deleting \r would collapse a CR-only file to
# one line and false-block it. The evidence gate's normalize_newlines is the twin.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
CONTENT=$(printf '%s' "$CONTENT" | awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }')

# The artifact as the parser reads it: the parser reads a path, and the text judged is in no
# file yet, so `_gs_page` writes it once to a temporary file removed on exit. The header is
# read once; `yaml_get` and `gs_has_key` answer from it. Only text opening on `---` is copied.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
GS_PAGE=""; GS_HEADER=""; GS_HEADED=0
case "$CONTENT" in ---|---$'\n'*) GS_HEADED=1 ;; esac
_gs_page() {
  [ -z "$GS_PAGE" ] || return 0
  GS_PAGE="$(mktemp "${TMPDIR:-/tmp}/bionic-page.XXXXXX")" || GS_PAGE=""
  [ -n "$GS_PAGE" ] || _gs_refuse no-temp-file
  trap 'rm -f "$GS_PAGE"' EXIT
  printf '%s\n' "$CONTENT" > "$GS_PAGE"
  GS_HEADER="$(plan_read_header "$GS_PAGE")" || GS_HEADER=""
}
# yaml_get <key> -> the header's value for <key>, empty when it is absent.
yaml_get() { plan_header_value "$GS_HEADER" "$1" || :; }
# gs_has_key <key> -> 0 when the header holds <key>, its value empty or not.
gs_has_key() { plan_header_value "$GS_HEADER" "$1" >/dev/null; }

# The misplacement verdict.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# Only the leading block is read, so a page showing frontmatter in a fence is no artifact.
# Either `canonical_sdlc_version` or `governing-skill: canonical-sdlc` makes a file an
# artifact; a file carrying neither is none of this hook's business.
if [ "$UNDER_DOCS_ROOT" -eq 0 ]; then
  [ "$GS_HEADED" = 0 ] || _gs_page
  if gs_has_key canonical_sdlc_version || [ "$(yaml_get governing-skill)" = canonical-sdlc ]; then
    case "$BASENAME" in
      *.spec.md|*.requirements.md) MISPLACED_SUBDIR=specs ;;
      adr-*.md)                    MISPLACED_SUBDIR=adrs ;;
      *)                           MISPLACED_SUBDIR=plans ;;
    esac
    _gs_refuse misplaced "$DOCS_ROOT" "$MISPLACED_SUBDIR" "$PROJECT_ROOT_FROM_PATH"
  fi
  # A write under a `.bionic` tree that is not the pinned one is refused whatever its
  # frontmatter; a path with no `.bionic` segment is untouched.
  # [WALL: tests/canonical-sdlc-governing-skill.test.sh]
  if [ -n "$TARGET_BIONIC" ] && [ "$TARGET_BIONIC" != "$PINNED_BIONIC" ]; then
    _gs_refuse unpinned "$TARGET_BIONIC" "$PINNED_BIONIC"
  fi
  exit 0
fi

if [ -z "$CONTENT" ]; then
  _gs_refuse no-content
fi

# The hint names the version to write at: 15 for a plan, 14 or 15 for any other document.
if [ "$GS_HEADED" = 0 ]; then
  case "$BASENAME" in
    *.plan.md) _gs_refuse no-frontmatter 15 ;;
    *) _gs_refuse no-frontmatter "15   # a document that is no plan may declare 14 or 15" ;;
  esac
fi

_gs_page

# Enforce presence of the governing-skill field with a non-empty value.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
GOVERNING=$(yaml_get governing-skill)

if [ -z "$GOVERNING" ]; then
  _gs_refuse no-governing
fi

# ---------- canonical-sdlc schema enforcement ----------
#
# The run marker is `canonical_sdlc_version`, which Step 0 stamps, not `governing-skill:`,
# which names the per-step skill (a plan declares `superpowers:writing-plans`).

SDLC_VERSION=$(yaml_get canonical_sdlc_version)

# No path reaches `exit 0` without passing the whole contract of the version it declares.
#
# A plan is written at 15. A plan at 14 on disk is an older run's document, admitted with
# nothing judged; a new plan at 14 is refused, naming 15; a write lowering a plan on disk
# from 15 is refused, since a version-14 plan is no gate's. Every other document may declare
# 14 or 15.
# [WALL: tests/plan-page.test.sh]
GS_V15=0
case "$BASENAME:$SDLC_VERSION" in
  *.plan.md:15) GS_V15=1 ;;
  *.plan.md:14) [ -f "$FILE_PATH" ] || _gs_refuse new-14
    [ "$(plan_read_header "$FILE_PATH" canonical_sdlc_version 2>/dev/null)" != canonical_sdlc_version=15 ] || _gs_refuse lowered "$SDLC_VERSION"
    exit 0 ;;
  *.plan.md:*) _gs_refuse bad-version "$SDLC_VERSION" "'15'" ;;
  *:14|*:15) ;;
  *) _gs_refuse bad-version "$SDLC_VERSION" "'14' or '15'" ;;
esac

# ---------- intent × rigor × scale, and the optional keys ----------
#
# The triple is required, each value from its enum; `mode:` is refused.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# review-cadence:, fix-policy:, fix-cap: are judged only when present, against lib/run.sh's
# vocabularies, which `task-add --born` and the landing line read too; an absent one takes
# the level's default. The empty fix-policy: is refused.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# walk: is optional here (the evidence gate requires it at Step 5); when present it is
# `required` or `exempt`.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
INTENT=$(yaml_get intent); RIGOR=$(yaml_get rigor); SCALE=$(yaml_get scale)
HAS_CAD=0; HAS_POL=0; HAS_CAP=0
gs_has_key review-cadence && HAS_CAD=1
gs_has_key fix-policy && HAS_POL=1
gs_has_key fix-cap && HAS_CAP=1
if write_gate_header_fault "$(yaml_get mode)" "$INTENT" "$RIGOR" "$SCALE" "$(yaml_get walk)" \
    "$HAS_CAD" "$(yaml_get review-cadence)" "$HAS_POL" "$(yaml_get fix-policy)" "$HAS_CAP" "$(yaml_get fix-cap)"; then
  _gs_refuse "${WG_FAULT[@]}"
fi


# ---------- floor-consistency checks (LOG-ONLY) ----------
#
# Each finding is one line in $HOME/.claude/logs/<project-slug>/sdlc-audit.md, outside every
# project tree, and on stderr; none blocks. Every read is fail-open.
# [INSTRUMENT]
#
# Rigor ordering: single(0) < double(1), on the level `rigor_level` reads (lib/run.sh); a
# word that is no level ranks -1.
rigor_rank() {
  case "$(rigor_level "$1")" in
    single) echo 0 ;;
    double) echo 1 ;;
    *) echo -1 ;;
  esac
}

# rigor-override: <user> <date> derived=<v> chosen=<v>. Presence only: a floor violation then
# logs "user-overridden". An invalid floor value is a data finding, not suppressed by it.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
RIGOR_OVERRIDE=$(yaml_get rigor-override)
log_floor_finding() {  # $1=check-id $2=violation-detail
  if [ -n "$RIGOR_OVERRIDE" ]; then
    log_finding "$1" "user-overridden"
  else
    log_finding "$1" "$2"
  fi
}

# rigor_minimum_of <text> -> the value on the first `rigor-minimum:` line of <text>, its
# trailing blanks and CR dropped; nothing when the key is not written.
rigor_minimum_of() {
  printf '%s\n' "$1" | awk '
    { sub(/\r$/, "") }
    index($0, "rigor-minimum:") == 1 { v = substr($0, 15); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); print v; exit }'
}

RR=$(rigor_rank "$RIGOR")
# A finding names a level by its word.
RL=$(rigor_level "$RIGOR")
# Intent floor and spike cap.
[ "$INTENT" = "incident-response" ] && [ "$RR" -lt 1 ] \
  && log_floor_finding intent-minimum "incident-response has a minimum of double, declared $RL"
[ "$INTENT" = "spike" ] && [ "$RR" -gt 0 ] \
  && log_floor_finding spike-cap "spike is capped at single, declared $RL"

# Project minimum: rigor-minimum: in <project>/.bionic/config.yaml; an invalid value is a
# finding, never a block.
# [INSTRUMENT]
# The old key rigor-floor: is refused, naming the new one (lib/alias.sh `alias_gone_text`);
# with no alias map loaded nothing is refused.
PF_TEXT="$(cat "$PROJECT_ROOT_FROM_PATH/.bionic/config.yaml" 2>/dev/null)"
declare -F alias_gone_text >/dev/null 2>&1 && alias_gone_text rigor-key "$PF_TEXT" \
  && _gs_refuse alias-project "$ALIAS_GONE_SAID" "$PROJECT_ROOT_FROM_PATH"
PF="$(rigor_minimum_of "$PF_TEXT")"
if [ -n "$PF" ]; then
  PR=$(rigor_rank "$PF")
  if [ "$PR" -lt 0 ]; then
    log_finding project-minimum "invalid rigor-minimum value '$PF' in config.yaml — allowed: single or double"
  elif [ "$RR" -lt "$PR" ]; then
    log_floor_finding project-minimum "project minimum $(rigor_level "$PF"), declared $RL"
  fi
fi

# Epic minimum: rigor-minimum: in the epic plan's header, fail-open; no plan or no key, no
# finding.
EPIC=$(yaml_get epic)
EF_PLAN="$DOCS_ROOT/plans/$EPIC/epic.plan.md"
if [ -n "$EPIC" ] && [ -r "$EF_PLAN" ]; then
  EF_KEYS="$(plan_read_header "$EF_PLAN" 2>/dev/null | sed 's/=.*/:/')"
  declare -F alias_gone_text >/dev/null 2>&1 && alias_gone_text rigor-key "$EF_KEYS" \
    && _gs_refuse alias-epic "$ALIAS_GONE_SAID" "$DOCS_ROOT" "$EPIC"
  EF="$(plan_read_header "$EF_PLAN" rigor-minimum 2>/dev/null)"; EF="${EF#rigor-minimum=}"
  if [ -n "$EF" ]; then
    ER=$(rigor_rank "$EF")
    # A word that is no level is the epic's own data finding, as the project floor's is.
    if [ "$ER" -lt 0 ]; then
      log_finding epic-minimum "invalid rigor-minimum value '$EF' in $EPIC's epic plan — allowed: single or double"
    elif [ "$RR" -lt "$ER" ]; then
      log_floor_finding epic-minimum "epic minimum $(rigor_level "$EF") (from $EPIC), declared $RL"
    fi
  fi
fi

# ---------- the lease wall: a plan write issued from inside a linked worktree ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# hooks/dispatch-preflight.sh holds the dispatch half. A plan is the run's and lives in the
# main checkout; written from a leased tree it lands on a branch nobody merges while every
# reader reads the main copy. Plans only; an agent context (`agent_type`) is allowed; any
# ambiguity passes. The payload's own cwd, not `BIONIC_CWD`, whose last rung is the hook
# process's `pwd`: the question is where the write was issued from.
case "$BASENAME" in
  *.plan.md)
    LEASE_AGENT=0
    [ -n "$(echo "$BIONIC_INPUT" | jq -r '.agent_type // empty')" ] && LEASE_AGENT=1
    LEASE_CWD=$(bionic_jq .cwd)
    if [ "$LEASE_AGENT" -eq 0 ] && [ -n "$LEASE_CWD" ] && [ -d "$LEASE_CWD" ] && git_tree_lease "$LEASE_CWD"; then
      _gs_refuse lease "$LEASE_CWD" "$BIONIC_LEASE_TOP" "$BIONIC_LEASE_MAIN"
    fi
    ;;
esac

# ---------- required frontmatter flags + model_plan ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
REQUIRED_OPT_IN=("cleanup_on_finish" "use_worktree")
REQUIRED_DISCRIMINATORS=("surface_type" "language" "has_ui" "multi_agent" "deploy_target")

MISSING=()
for flag in "${REQUIRED_OPT_IN[@]}" "${REQUIRED_DISCRIMINATORS[@]}"; do
  if ! gs_has_key "$flag"; then
    MISSING+=("$flag")
  fi
done

# `model_plan`, the Step-0 model-tier decision, is required too.
if ! gs_has_key model_plan; then
  MISSING+=("model_plan")
fi

if [ "${#MISSING[@]}" -gt 0 ]; then
  _gs_refuse missing-flags "${MISSING[*]}" "${REQUIRED_OPT_IN[*]}" "${REQUIRED_DISCRIMINATORS[*]}"
fi

# ---------- a version-15 plan holds only what a person wrote ----------
# [WALL: tests/plan-page.test.sh]
#
# `plan_read_faults` names each part version 15 has no place for (a matrix, a state or
# handoff section, a Tasks cell outside the nine authored ones, a header key the reader
# does not answer from), all in one refusal. The Tasks rows are held to `units_validate`.
# A criterion's Task cell must name rows of that table (`plan_read_criterion_faults`), or
# the criterion is owed at no step. An Edit the hook could not apply is not judged.
if [ "$GS_V15" -eq 1 ] && { [ "$TOOL" != "Edit" ] || [ "$EDIT_APPLIED" -eq 1 ]; }; then
  if GS_FAULTS="$(plan_read_faults "$GS_PAGE")"; then
    _gs_refuse version-15 "$GS_FAULTS"
  fi
  if GS_FAULTS="$(plan_read_criterion_faults "$GS_PAGE")"; then
    _gs_refuse criterion-task "$GS_FAULTS"
  fi
  if [ "$SCALE" != "task" ] && units_rows "$GS_PAGE" >/dev/null 2>&1 && GS_FAULTS="$(units_validate "$GS_PAGE" "$FILE_PATH" 2>/dev/null)"; [ -n "$GS_FAULTS" ]; then
    _gs_refuse tasks-invalid "$(yaml_get sdlc-step)" "$GS_FAULTS" 1
  fi
fi

# ---------- design wall: the three-way rule ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# A wave- or epic-scale `*.spec.md` Write is refused unless it carries a flush-left
# `## Design` section, a `design:` pointer to a file carrying one, or a `design-waived:`
# key. Presence and resolution only: the section's quality is ratified at the Step-3
# approval. Task scale and plans are untouched; keyed on the name, wherever it is filed.
case "$BASENAME" in
  *.spec.md)
    if [ "$TOOL" = "Write" ] && { [ "$SCALE" = "wave" ] || [ "$SCALE" = "epic" ]; }; then

      # Absolute stands, a docs-root subdirectory leader is docs-root-relative, anything
      # else project-relative. Not contained to the docs root: an epic design may sit outside.
      resolve_design_path() {  # $1 = raw design: value
        case "$1" in
          /*) printf '%s\n' "$1" ;;
          specs/*|plans/*|adrs/*|incidents/*|record/*) printf '%s/%s\n' "$DOCS_ROOT" "$1" ;;
          *)  printf '%s/%s\n' "$PROJECT_ROOT_FROM_PATH" "$1" ;;
        esac
      }

      # Every block names all three ways out.
      block_design() { _gs_refuse design "$SCALE" "$1"; }  # $1 = what went wrong

      # `## Design` is a section as `plan_read_heading` names one: flush left, the whole
      # word, never inside a fence. It reads the pointer target too, line ends translated.
      # [WALL: tests/canonical-sdlc-governing-skill.test.sh]

      DESIGN_POINTER=$(yaml_get design)
      # Presence only, so a bare `design-waived:` still counts as a waiver.
      DESIGN_WAIVED=0
      if gs_has_key design-waived; then
        DESIGN_WAIVED=1
      fi

      # PRECEDENCE: a waiver silences everything, a broken pointer beside it included;
      # below it a present `design:` pointer is validated whether or not the spec has its
      # own section, since the Step-3 approval prints it for the user to open; only with no
      # pointer is the section read in place.
      # [WALL: tests/canonical-sdlc-governing-skill.test.sh]
      if [ "$DESIGN_WAIVED" -eq 1 ]; then
        :
      elif [ -n "$DESIGN_POINTER" ]; then
        # A `..` component is refused outright, even when the climb lands on a real design.
        if grep -qE '(^|/)\.\.(/|$)' <<< "$DESIGN_POINTER"; then
          block_design "design: '$DESIGN_POINTER' climbs out with a '..' component and is refused."
        fi
        DESIGN_ABS=$(resolve_design_path "$DESIGN_POINTER")
        if [ ! -f "$DESIGN_ABS" ]; then
          block_design "design: '$DESIGN_POINTER' names no file (resolved to $DESIGN_ABS)."
        fi
        if ! plan_read_heading "$DESIGN_ABS" Design >/dev/null 2>&1; then
          block_design "design: '$DESIGN_POINTER' resolves to $DESIGN_ABS, which carries no flush-left '## Design' section."
        fi
      elif ! plan_read_heading "$GS_PAGE" Design >/dev/null; then
        block_design "no design. It carries no '## Design' section, no 'design:' pointer and no waiver."
      fi
    fi
    ;;
esac

# ---------- adrs: pointer arm ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# A spec's `adrs:` names one ADR path, or several joined by ` · `, each resolved as
# `design:` is and refused on a `..` component. From `sdlc-step` 3 each must exist; at Step 2
# the ADR is drafted alongside the spec. Presence only. No `adrs:` is never refused. Its own
# resolver, since the design arm's is defined only when that arm ran.
case "$BASENAME" in
  *.spec.md)
    if [ "$TOOL" = "Write" ] && { [ "$SCALE" = "wave" ] || [ "$SCALE" = "epic" ]; }; then
      ADRS_STEP=$(yaml_get sdlc-step)
      case "$ADRS_STEP" in
        ''|*[!0-9]*) ;;  # non-numeric or empty sdlc-step -> not in scope
        *)
          if [ "$ADRS_STEP" -ge 3 ] 2>/dev/null; then
            ADRS_RAW=$(yaml_get adrs)
            if [ -n "$ADRS_RAW" ]; then
              resolve_adrs_path() {  # $1 = one raw adrs: path
                case "$1" in
                  /*) printf '%s\n' "$1" ;;
                  specs/*|plans/*|adrs/*|incidents/*|record/*) printf '%s/%s\n' "$DOCS_ROOT" "$1" ;;
                  *)  printf '%s/%s\n' "$PROJECT_ROOT_FROM_PATH" "$1" ;;
                esac
              }
              while IFS= read -r ADR_ONE; do
                [ -n "$ADR_ONE" ] || continue
                if grep -qE '(^|/)\.\.(/|$)' <<< "$ADR_ONE"; then
                  _gs_refuse adrs-climb "$ADRS_STEP" "$ADR_ONE"
                fi
                ADR_ABS=$(resolve_adrs_path "$ADR_ONE")
                if [ ! -f "$ADR_ABS" ]; then
                  _gs_refuse adrs-missing "$ADRS_STEP" "$ADR_ONE" "$ADR_ABS"
                fi
              done < <(printf '%s\n' "$ADRS_RAW" | awk '{
                n = split($0, parts, /[ \t]*·[ \t]*/)
                for (i = 1; i <= n; i++) {
                  e = parts[i]
                  gsub(/^[ \t]+|[ \t]+$/, "", e)
                  if (e != "") print e
                }
              }')
            fi
          fi
          ;;
      esac
    fi
    ;;
esac

# ---------- the goal-paragraph rule ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# A requirements, spec or plan document at wave or epic scale opens with a `## Goal`
# section, one concise paragraph, first after the title. At task scale the three artifacts
# are one session plan, so there is no shape to hold. Write only.
case "$BASENAME" in
  *.plan.md|*.spec.md|*.requirements.md)
    if [ "$TOOL" = "Write" ] && { [ "$SCALE" = "wave" ] || [ "$SCALE" = "epic" ]; }; then

      # Fence-aware: a fenced `## Goal` is an example. Frontmatter lines never begin with
      # `## `, so the first `^## ` line of CONTENT is the body's first heading.
      GOAL_FIRST_HEADING=$(printf '%s\n' "$CONTENT" | awk '
        /^[[:space:]]*```/ { fence = !fence; next }
        fence { next }
        /^## / { print; exit }
      ')

      case "$GOAL_FIRST_HEADING" in
        '## Goal'|'## Goal '*)
          # An empty section, nothing but blanks before the next heading, is refused too.
          GOAL_SECTION_BODY=$(printf '%s\n' "$CONTENT" | awk '
            /^[[:space:]]*```/ { fence = !fence; next }
            fence { next }
            /^## Goal([[:space:]]|$)/ { ingoal = 1; next }
            ingoal && /^## / { exit }
            ingoal { print }
          ')
          if ! grep -qE '[^[:space:]]' <<< "$GOAL_SECTION_BODY"; then
            _gs_refuse goal-empty "$SCALE"
          fi
          ;;
        *)
          _gs_refuse goal-first "$SCALE"
          ;;
      esac
    fi
    ;;
esac

# ---------- the theme rule: a wave's or an epic's requirements are grouped under its themes ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# The situation report reads the themes as the run's goals (lib/plan.sh `plan_themes`). A
# theme is a `## ` section holding a `### REQ-` heading, opening on one sentence; three to
# six of them. A flat `## Requirements` list and a REQ under no `## ` section are refused by
# name. REQs stay `###`, as `readreq` and payload/scripts/card.sh read them.
#
# Wave and epic scale, Write only; a document with no `### REQ-` heading is not judged.
# "A sentence" is the first non-blank body line, not a heading, list item, table row, quote,
# fence or `key:` line, ending on `.`, `!` or `?`.
case "$BASENAME" in
  *.requirements.md)
    if [ "$TOOL" = "Write" ] && { [ "$SCALE" = "wave" ] || [ "$SCALE" = "epic" ]; }; then
      THEME_FAULT=$(printf '%s\n' "$CONTENT" | awk '
        /^[[:space:]]*```/ { if (h != "" && first == "") first = "```"; fence = !fence; next }
        fence { next }
        /^## / { h = substr($0, 4); sub(/[ \t]+$/, "", h); first = ""; next }
        /^### REQ-/ {
          id = substr($0, 5); sub(/[ \t].*$/, "", id)
          if (h == "") { if (fault == "") fault = "none\t" id; next }
          if (h ~ /^Requirements([ \t]|$)/) { if (fault == "") fault = "flat\t" id; next }
          if (!(h in theme)) { theme[h] = 1; n++
            if (fault == "" && !(first ~ /^[^#>|*+ \t-]/ && first !~ /^[0-9]+[.)][ \t]/ && first !~ /^[A-Za-z_-]+:/ && first ~ /[.!?]$/)) fault = "sentence\t" h }
          next }
        h != "" && first == "" && /[^[:space:]]/ { first = $0; sub(/[ \t]+$/, "", first) }
        END { if (fault == "" && n && (n < 3 || n > 6)) fault = "count\t" n; print fault }')
      if [ -n "$THEME_FAULT" ]; then
        _gs_refuse theme "$THEME_FAULT" "$SCALE"
      fi
    fi
    ;;
esac

# ---------- tree creation on first lifecycle use ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# The first canonical-sdlc artifact write creates the tree, keyed on
# `canonical_sdlc_version` (a Step-3 plan's `governing-skill:` names another skill). Not a
# SessionStart hook, which would create `.bionic/` in every repo opened. At the one
# admitting `exit 0`, past every gate: a call denied leaves nothing behind. Idempotent and
# never blocking; the redirect is braced so an admitted call leaves stderr clean. The
# leaders hang off `$DOCS_ROOT`, so a configured `docs-root:` gets its own tree.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
if [ -n "$SDLC_VERSION" ]; then
  mkdir -p \
    "$(tmp_root "$PROJECT_ROOT_FROM_PATH")" \
    "$DOCS_ROOT/specs" \
    "$DOCS_ROOT/plans" \
    "$DOCS_ROOT/adrs" \
    "$DOCS_ROOT/incidents" \
    2>/dev/null
  BIONIC_GITIGNORE="$(bionic_root "$PROJECT_ROOT_FROM_PATH")/.gitignore"
  [ -f "$BIONIC_GITIGNORE" ] || { printf '*\n' > "$BIONIC_GITIGNORE"; } 2>/dev/null
fi

# The write is admitted: its bytes are the tool's from before they reach the disk (gs_owe_plan).
gs_owe_plan

exit 0
