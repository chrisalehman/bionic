#!/bin/bash
# GOVERNING-SKILL GATE: Blocks Write and Edit to canonical-sdlc artifact
# files that lack the required governing-skill frontmatter.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# Scope: <docs-root>/{specs,plans,adrs,incidents}/ files named
#   *.plan.md | *.spec.md | *.requirements.md | adr-*.md | continuation*.md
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
# Exit 2 blocks the tool call. Scoped by the session's engagement under the artifact's root.

set -u

BIONIC_INPUT=$(cat)
TOOL=$(echo "$BIONIC_INPUT" | jq -r '.tool_name // empty')

# PreToolUse is the wall. PostToolUse|Write is the bind arm: a new plan is an open run only
# once the tool has written it. An absent event reads as the wall.
EVENT=$(echo "$BIONIC_INPUT" | jq -r '.hook_event_name // empty')

case "$TOOL" in
  Write|Edit) ;;
  *) exit 0 ;;
esac

FILE_PATH=$(echo "$BIONIC_INPUT" | jq -r '.tool_input.file_path // empty')
if [ -z "$FILE_PATH" ]; then
  exit 0
fi

# In scope: under an artifact directory of the docs root, with an enforced name.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# The project root is lib/root.sh `project_root`, a linked worktree mapped onto its main
# repository, so every worktree shares one `.bionic/`. `docs-root:` in config.yaml moves
# the docs root from <root>/.bionic/docs/.

# Paths are compared in physical form, or a project reached through a symlink (macOS /tmp)
# would be false-blocked. `.` and `..` fold lexically first (`path_normal`), since the climb
# resolves only the existing prefix and Write creates missing parents.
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
    # Fail open with the folded spelling, never the raw one.
    printf '%s\n' "$folded"
  fi
}


# ---------- the library ----------
#
# FAIL CLOSED: a wall that cannot read its library cannot say a write is safe.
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
# shellcheck source=/dev/null
. "$BIONIC_LIB/binding.sh"
# The one parser of a plan's header, headings and tables.
# shellcheck source=/dev/null
. "$BIONIC_LIB/plan-read.sh"
# The one reader of `## Tasks`.
# shellcheck source=/dev/null
. "$BIONIC_LIB/units.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/write-gate.sh"
# The after-arm seals a plan the tool wrote, so the commit gate can tell it from one changed
# around the tool.
# shellcheck source=/dev/null
. "$BIONIC_LIB/seal.sh"

# _gs_refuse <key> [<fact>...] — refuse in lib/write-gate.sh's words, for this artifact.
_gs_refuse() { write_gate_refuse "$1" "$BASENAME" "$FILE_PATH" "${@:2}"; }

# The context in one call. Engagement is asked of the artifact's own root, not this cwd's.
bionic_context 2>/dev/null || exit 0

# ---------- THE MEMORY-STORE ARM ----------
#
# The Write/Edit half of `wall_memory_store` (lib/walls.sh): an engaged session never writes
# `<claude home>/projects/*/memory`. Asked on the session's engagement, since the store sits
# in no project; PreToolUse only; folded so `..` cannot walk around it.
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
# The Write/Edit half of hooks/bash-walls.sh's refusal: `<common git dir>/bionic-seal/`
# changes only by the tool's library code, for every session.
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

# The `log_finding` values (lib/root.sh). The root is a variable: the bind arm files under
# the session's engaged root. Findings never block.
# [INSTRUMENT]
BIONIC_FINDING_CHANNEL="governing-skill"
BIONIC_FINDING_SUBJECT="$FILE_PATH"
GS_FINDING_ROOT="$PROJECT_ROOT_FROM_PATH"
bionic_finding_root() { printf '%s' "$GS_FINDING_ROOT"; }

# ---------- THE ENGAGEMENT GUARD ----------
#
# Nothing applies until the skill writes `.bionic/tmp/engaged-<sid>.state` under the
# artifact's root; anything unreadable reads as not engaged. The bind arm asks of the
# session's own root instead. The line stays at column zero for the cross-gate roster.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
if [ "$EVENT" != "PostToolUse" ]; then
engaged_session "$PROJECT_ROOT_FROM_PATH" "$BIONIC_SID" || exit 0
fi

# ---------- THE BIND ARM: a new run's plan claims the session that wrote it ----------
#
# PostToolUse only, so it cannot block: every path exits 0 and changes at most the
# session's marker and the plan's seal. The first Write of a plan creates a run, so a
# session binds then, rebinding without asking. `bind_plan` decides what is a plan. Every
# decline is logged; a Write that is no bionic artifact leaves in silence.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]

# gs_bind_fold <physicalized target> <engaged root> -> the target re-rooted onto <engaged
# root>, or exit 1 when it does not belong to a linked worktree of that root, or the
# re-rooted file does not exist. A worktree's `.bionic/` is never checked out.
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

# gs_bind_decline <the guard, in words> — log one decline (stderr and the audit file).
gs_bind_decline() { log_finding "bind" "$1"; }

# gs_bind_decline_unengaged <the guard, in words> — the same stderr line with no journal
# write: an unengaged session gave no consent to one.
gs_bind_decline_unengaged() { echo "canonical-sdlc [bind]: $1" >&2; }

# gs_seal_plan — seal the plan this Write or Edit left on disk (lib/seal.sh `seal_write --vouch
# plan`), and say so only when the seal could not be made.
#
# The after-arm runs only for an admitted, successful call, so only written bytes are
# sealed, and only when they are what gs_owe_plan noted. Only an open run's plan with its
# log. The caller exits 0 whatever this answers: a failure costs a changed reading at the
# next commit, the safe direction.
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

# gs_owe_plan — at the admit of a plan write, tell the seal the digest of the exact bytes
# the tool will write (lib/seal.sh `seal_owe_plan`), so a check before the after-arm reads
# them as owed. Only a plan a seal already stands for; nothing here refuses.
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
  # Write and Edit are both sealed; only a Write binds.

  # ---------- THE ROOT THIS ARM TRUSTS ----------
  #
  # The root the session engaged under; the artifact's root is the second rung.
  GS_BIND_ROOT=""
  if engaged_session "$BIONIC_ROOT" "$BIONIC_SID"; then
    GS_BIND_ROOT="$BIONIC_ROOT"
  elif engaged_session "$PROJECT_ROOT_FROM_PATH" "$BIONIC_SID"; then
    GS_BIND_ROOT="$PROJECT_ROOT_FROM_PATH"
  fi
  # The root every sentence below names.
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
  #   run      a plan or incident of this root: the only shape that binds
  #   docs     under its docs tree, neither
  #   default  under `<root>/.bionic/docs` while `docs-root:` points elsewhere
  #   foreign  a plan path of another root
  #   other    not a bionic artifact: nothing is said
  GS_BIND_SHAPE=other
  case "$GS_BIND_TARGET" in
    "$GS_BIND_DOCS"/plans/*|"$GS_BIND_DOCS"/incidents/*) GS_BIND_SHAPE=run ;;
    "$GS_BIND_DOCS"/*)                                   GS_BIND_SHAPE=docs ;;
    "$GS_BIND_DEFAULT"/*)                                GS_BIND_SHAPE=default ;;
    */docs/plans/*|*/docs/incidents/*)                   GS_BIND_SHAPE=foreign ;;
  esac
  [ "$GS_BIND_SHAPE" = other ] && exit 0

  # An unengaged session hears only that its plan bound nothing; nothing is written or sealed.
  if [ -z "$GS_BIND_ROOT" ]; then
    [ "$TOOL" = Write ] && [ "$GS_BIND_SHAPE" = run ] \
      && gs_bind_decline_unengaged "engagement absent under $GS_BIND_SAY_ROOT"
    exit 0
  fi

  # Sealed before any bind decline. A folded target is not sealed: the tool wrote the
  # tree's copy.
  [ "$GS_BIND_SHAPE" = run ] && [ -z "$GS_BIND_FOLDED" ] && gs_seal_plan

  # An Edit never binds.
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

  # An agent payload carries the dispatcher's `session_id`; its write never rebinds the
  # dispatcher.
  case "$(echo "$BIONIC_INPUT" | jq -r '.agent_id // empty' 2>/dev/null)" in
    ?*) gs_bind_decline "a dispatched agent's write never rebinds its dispatcher"
        exit 0 ;;
  esac

  # An overwrite (`tool_response.type` = update) is not a new run; an absent type binds.
  case "$(echo "$BIONIC_INPUT" | jq -r '.tool_response.type // empty' 2>/dev/null)" in
    update) gs_bind_decline "the write updated an existing file (tool_response.type=update)"
            exit 0 ;;
  esac

  if [ ! -f "$FILE_PATH" ]; then
    gs_bind_decline "the written file is not on disk"
    exit 0
  fi

  GS_BIND_RC=0
  bind_plan "$GS_BIND_ROOT" "$BIONIC_SID" "$GS_BIND_TARGET" write || GS_BIND_RC=$?
  if [ "$GS_BIND_RC" -eq 0 ]; then
    echo "governing-skill: session bound to $GS_BIND_TARGET" >&2
  else
    # `BIND_REFUSAL` names the refusal; `:-` for an older library under `set -u`.
    gs_bind_decline "${BIND_REFUSAL:-refused} — $GS_BIND_TARGET under $GS_BIND_ROOT"
  fi
  exit 0
fi


# ---------- THE SESSION'S RUN ----------
#
# Announced on stderr, never blocking: a fallback to the newest plan, a closed bound plan
# (never replaced by another run), an unreadable one.
GS_RUN=$(session_run "$PROJECT_ROOT_FROM_PATH" "$BIONIC_SID" 2>/dev/null) || :
case "$GS_RUN" in
  fallback\ *)
    echo "governing-skill: run resolved by newest-plan fallback (session unbound) — ${GS_RUN#fallback }" >&2 ;;
  bound-closed\ *)
    echo "governing-skill: bound plan closed — ${GS_RUN#bound-closed }; this session has no open run" >&2 ;;
  bound-unreadable\ *)
    echo "governing-skill: bound plan unreadable — ${GS_RUN#bound-unreadable }" >&2 ;;
esac

# Engagement under the artifact's root arms the rest; the run verdict does not, since a
# wave's plan is written before its run exists.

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
#   IN_SCOPE        — in an enforced subdirectory: the full contract applies.
#   UNDER_DOCS_ROOT — anywhere under the docs root: the file is placed.
# An artifact outside the docs root is refused; the docs root is computed, so a new project's
# first artifact passes. FILE_PATH keeps the session's spelling for the messages.
FILE_PATH_MATCH=$(physicalize "$FILE_PATH")
DOCS_ROOT_MATCH=$(physicalize "$DOCS_ROOT")

# ---------- pinned-root wall ----------
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# TARGET_BIONIC is the deepest `.bionic` segment of the write's path (`%`), the tree it
# lands in; any but PINNED_BIONIC is refused.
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

if [ "$UNDER_DOCS_ROOT" -eq 1 ] && { [ "$IN_SCOPE" -eq 0 ] || [ "$ENFORCE" -eq 0 ]; }; then
  exit 0
fi

# The content that will exist after the tool runs: a Write's `content`; an Edit applied to
# the file (`_gs_edit_project`). An Edit the hook cannot apply leaves the file's content and
# `EDIT_APPLIED=0`: the tool will fail on it, and the wall judges only what it observes.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
#
# One literal jq split and join over the file read whole: no replacement syntax to quote,
# and no shell substitution whose cost on a large plan passes the 10 s timeout. Parts: 1
# absent, 2 unique. The applied flag is the output's last byte.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh §SPLICE]
# [WALL: tests/hook-timeout.test.sh]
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
  # gs_owe_plan's bytes, before the normalization below.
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
      # Misplacement probe only: the frontmatter is all it reads.
      CONTENT=$(head -c 8192 "$FILE_PATH")
    fi
  fi
fi

# Line endings to \n, translating a lone \r rather than deleting it, which would collapse a
# CR-only file to one line. Every parse below is line-anchored.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
CONTENT=$(printf '%s' "$CONTENT" | awk '{ sub(/\r$/, ""); gsub(/\r/, "\n"); print }')

# The judged text is in no file yet and the parser reads a path: `_gs_page` writes it once
# to a temporary file and reads the header once. Only text opening on `---`.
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
# An artifact is a file whose leading block holds `canonical_sdlc_version` or
# `governing-skill: canonical-sdlc`; any other file is none of this hook's business.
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
  # A write into a `.bionic` tree that is not the pinned one is refused.
  # [WALL: tests/canonical-sdlc-governing-skill.test.sh]
  if [ -n "$TARGET_BIONIC" ] && [ "$TARGET_BIONIC" != "$PINNED_BIONIC" ]; then
    _gs_refuse unpinned "$TARGET_BIONIC" "$PINNED_BIONIC"
  fi
  exit 0
fi

if [ -z "$CONTENT" ]; then
  _gs_refuse no-content
fi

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
# Keyed on `canonical_sdlc_version`, which Step 0 stamps; `governing-skill:` names the
# per-step skill.

SDLC_VERSION=$(yaml_get canonical_sdlc_version)

# A plan is written at 15. On disk at 14 it is an older run's document, admitted unjudged; a
# new plan at 14, or a write lowering 15, is refused. Other documents declare 14 or 15.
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
# The triple is required from its enums; `mode:` is refused.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
# review-cadence:, fix-policy:, fix-cap: and walk: are judged only when present, against
# lib/run.sh's vocabularies; an empty fix-policy: is refused.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh]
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
# Each finding is a line in $HOME/.claude/logs/<project-slug>/sdlc-audit.md and on stderr;
# none blocks, every read fails open.
# [INSTRUMENT]
#
# Rigor rank: single 0, double 1, anything else -1.
rigor_rank() {
  case "$(rigor_level "$1")" in
    single) echo 0 ;;
    double) echo 1 ;;
    *) echo -1 ;;
  esac
}

# rigor-override: present turns a floor violation into "user-overridden"; an invalid floor
# value is still its own finding.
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
RL=$(rigor_level "$RIGOR")
[ "$INTENT" = "incident-response" ] && [ "$RR" -lt 1 ] \
  && log_floor_finding intent-minimum "incident-response has a minimum of double, declared $RL"
[ "$INTENT" = "spike" ] && [ "$RR" -gt 0 ] \
  && log_floor_finding spike-cap "spike is capped at single, declared $RL"

# Project minimum: rigor-minimum: in <project>/.bionic/config.yaml.
# [INSTRUMENT]
# The old rigor-floor: key is refused, naming the new one (lib/alias.sh).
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

# Epic minimum: rigor-minimum: in the epic plan's header.
EPIC=$(yaml_get epic)
EF_PLAN="$DOCS_ROOT/plans/$EPIC/epic.plan.md"
if [ -n "$EPIC" ] && [ -r "$EF_PLAN" ]; then
  EF_KEYS="$(plan_read_header "$EF_PLAN" 2>/dev/null | sed 's/=.*/:/')"
  declare -F alias_gone_text >/dev/null 2>&1 && alias_gone_text rigor-key "$EF_KEYS" \
    && _gs_refuse alias-epic "$ALIAS_GONE_SAID" "$DOCS_ROOT" "$EPIC"
  EF="$(plan_read_header "$EF_PLAN" rigor-minimum 2>/dev/null)"; EF="${EF#rigor-minimum=}"
  if [ -n "$EF" ]; then
    ER=$(rigor_rank "$EF")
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
# A plan lives in the main checkout; from a leased tree it would land on a writer's branch.
# An agent (`agent_type`) is allowed, any doubt passes. The payload's own cwd: the question
# is where the write was issued from. hooks/dispatch-preflight.sh holds the dispatch half.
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

if ! gs_has_key model_plan; then
  MISSING+=("model_plan")
fi

if [ "${#MISSING[@]}" -gt 0 ]; then
  _gs_refuse missing-flags "${MISSING[*]}" "${REQUIRED_OPT_IN[*]}" "${REQUIRED_DISCRIMINATORS[*]}"
fi

# ---------- a version-15 plan holds only what a person wrote ----------
# [WALL: tests/plan-page.test.sh]
#
# `plan_read_faults` names every part version 15 has no place for, in one refusal; the Tasks
# rows meet `units_validate`; a criterion's Task cell names rows of that table
# (`plan_read_criterion_faults`). An Edit the hook could not apply is not judged.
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
# A wave- or epic-scale `*.spec.md` Write needs a flush-left `## Design` section, a
# `design:` pointer to a file holding one, or a `design-waived:` key. Presence only.
case "$BASENAME" in
  *.spec.md)
    if [ "$TOOL" = "Write" ] && { [ "$SCALE" = "wave" ] || [ "$SCALE" = "epic" ]; }; then

      # Absolute stands; a docs-root leader is docs-root-relative; else project-relative.
      resolve_design_path() {  # $1 = raw design: value
        case "$1" in
          /*) printf '%s\n' "$1" ;;
          specs/*|plans/*|adrs/*|incidents/*|record/*) printf '%s/%s\n' "$DOCS_ROOT" "$1" ;;
          *)  printf '%s/%s\n' "$PROJECT_ROOT_FROM_PATH" "$1" ;;
        esac
      }

      block_design() { _gs_refuse design "$SCALE" "$1"; }  # $1 = what went wrong

      # A section as `plan_read_heading` reads one: flush left, whole word, not fenced.
      # [WALL: tests/canonical-sdlc-governing-skill.test.sh]

      DESIGN_POINTER=$(yaml_get design)
      DESIGN_WAIVED=0
      if gs_has_key design-waived; then
        DESIGN_WAIVED=1
      fi

      # PRECEDENCE: a waiver silences all; a present pointer is validated even beside a
      # section, since the Step-3 approval prints it; with no pointer the section is read.
      # [WALL: tests/canonical-sdlc-governing-skill.test.sh]
      if [ "$DESIGN_WAIVED" -eq 1 ]; then
        :
      elif [ -n "$DESIGN_POINTER" ]; then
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
# Each path of a spec's `adrs:` (joined by ` · `) resolves as `design:` does, is refused on
# `..`, and from `sdlc-step` 3 must exist. Its own resolver: the design arm's may not exist.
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
# A wave- or epic-scale requirements, spec or plan Write opens with a non-empty `## Goal`
# section, first after the title.
case "$BASENAME" in
  *.plan.md|*.spec.md|*.requirements.md)
    if [ "$TOOL" = "Write" ] && { [ "$SCALE" = "wave" ] || [ "$SCALE" = "epic" ]; }; then

      # The first unfenced `^## ` line: frontmatter lines never begin so.
      GOAL_FIRST_HEADING=$(printf '%s\n' "$CONTENT" | awk '
        /^[[:space:]]*```/ { fence = !fence; next }
        fence { next }
        /^## / { print; exit }
      ')

      case "$GOAL_FIRST_HEADING" in
        '## Goal'|'## Goal '*)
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
# The themes are the run's goals (lib/plan.sh `plan_themes`): three to six `## ` sections,
# each holding a `### REQ-` heading and opening on a sentence (a plain line ending on `.`,
# `!` or `?`). A flat `## Requirements` list or a REQ under no section is refused. Wave and
# epic scale, Write only, once a `### REQ-` heading exists.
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
# Created at the admitting `exit 0`, so a denied call leaves nothing, and keyed on
# `canonical_sdlc_version`. Not at SessionStart, which would create it in every repo.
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

# Admitted: tell the seal the bytes (gs_owe_plan).
gs_owe_plan

exit 0
