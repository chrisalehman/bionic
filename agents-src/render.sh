#!/usr/bin/env bash
# agents-src/render.sh — renders the repo's GENERATED markdown from the templates and shared
# blocks in this directory. Each shared text has one copy, so the finals cannot disagree.
# This directory is build-time only and lies outside payload/, so it never ships.
#
# RENDER UNITS, templates dir -> output dir (RENDER_UNITS below):
#   agents-src/templates/                         -> agents/                     role files
#   agents-src/templates/commands/                -> payload/commands/           command files
#   agents-src/templates/skills/canonical-sdlc/   -> skills/canonical-sdlc/      the skill
#   agents-src/templates/skills/canonical-sdlc/steps/ -> skills/canonical-sdlc/steps/
#   agents-src/templates/context/                 -> payload/context/            dispatch terms
# A shared block is agents-src/blocks/<name>.md, body text only. Headings stay in templates.
#
# DIRECTIVES, each on a line of its own:
#   <!-- GENERATED-HEADER -->    the do-not-edit header; exactly one per template, after the
#                                frontmatter fence, since a fence must start on line 1.
#   <!-- INJECT: <name> -->      blocks/<name>.md between <!-- NAME-BEGIN --> and
#                                <!-- NAME-END -->, NAME the block's filename upper-cased.
#   <!-- AGENT-ROSTER -->        one table row per role, from its template's frontmatter.
# PLACEHOLDERS, replaced inline in any template line or block:
#   @@PLAN_EDIT_HOW@@, @@FIRST_PRINCIPLES@@  the constant so named, of lib/plan-read.sh and lib/opinion.sh.
#   @@PLUGIN_VERSION@@           .version of payload/.claude-plugin/plugin.json, baked at
#                                render time so a shipped page reads no file at run time.
# A missing block, plugin.json or version fails the render: a final with a hole in it
# would leave --check green.
#
# USAGE
#   bash agents-src/render.sh            rewrite every final and the checksum manifest
#                                        (payload/integrity/rendered.sha256, which
#                                        /bionic:doctor reads)
#   bash agents-src/render.sh --check    render into memory and diff against the committed
#                                        finals and manifest; exit 1 with the diff if any
#                                        differ, whether a final was hand-edited or a source
#                                        was edited without a re-render
#   bash agents-src/render.sh --archive  the same comparison with the sources taken from
#                                        `git archive HEAD`. Implies --check; no write form.
#
# THE ARCHIVE ARM. --check renders from the sources on disk, so an untracked, ignored or
# unstaged input passes there while a clone of HEAD renders something else; --archive's
# red names the file whose input is not committed.
#
# Paths derive from this script's location, never $PWD; templates render in C byte order, case folded.

set -uo pipefail
export LC_ALL=C

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_DIR="$(cd "$SELF_DIR/.." && pwd -P)"

# Sources are read under SRC_ROOT; the committed finals and the manifest live under
# OUT_ROOT. Only --archive separates them, pointing SRC_ROOT at an unpacked HEAD.
SRC_ROOT="$REPO_DIR"
OUT_ROOT="$REPO_DIR"

# One row per unit, templates dir|output dir, both repo-relative. Every loop below reads
# it, so a new unit is one row and cannot be rendered yet invisible to --check.
RENDER_UNITS="
agents-src/templates|agents
agents-src/templates/commands|payload/commands
agents-src/templates/skills/canonical-sdlc|skills/canonical-sdlc
agents-src/templates/context|payload/context
agents-src/templates/skills/canonical-sdlc/steps|skills/canonical-sdlc/steps
"

ROLES="auditor critic implementor researcher senior-implementor test-runner"

# THE CHECKSUM MANIFEST: one sha256 row per rendered output, in render order, so a write
# and a --check produce the same bytes. /bionic:doctor compares an install against it.
# Written by the command that writes the finals, so it cannot ship stale. Paths are
# plugin-root-relative: payload/ is the plugin root, and agents/ and skills/ are reached
# from it by symlinks of the same name.
MANIFEST_REL="payload/integrity/rendered.sha256"
PLUGIN_JSON_REL="payload/.claude-plugin/plugin.json"
VERSION_PLACEHOLDER='@@PLUGIN_VERSION@@'
HOW_PLACEHOLDER='@@PLAN_EDIT_HOW@@'
PLAN_LIB_REL="payload/scripts/lib/plan-read.sh"
FP_TOKEN='@@FIRST_PRINCIPLES@@'
OPINION_LIB_REL="payload/scripts/lib/opinion.sh"

# Every path a root decides. Called now, so nothing is unset under `set -u`, and again
# after the argument parse, the only thing that moves SRC_ROOT.
derive_roots() {
  SRC_DIR="$SRC_ROOT/agents-src"
  BLOCK_DIR="$SRC_DIR/blocks"
  PLUGIN_JSON="$SRC_ROOT/$PLUGIN_JSON_REL"
  PLAN_LIB="$SRC_ROOT/$PLAN_LIB_REL"
  OPINION_LIB="$SRC_ROOT/$OPINION_LIB_REL"
  MANIFEST="$OUT_ROOT/$MANIFEST_REL"
}
derive_roots

die() { echo "render.sh: $1" >&2; exit 1; }

# The plugin version, read once, and only when a template carries the placeholder. jq when
# present, else a sed field read: both give the same bytes for this manifest, and an empty
# result is a failure, never a default.
PLUGIN_VERSION=""
plugin_version() {
  [ -n "$PLUGIN_VERSION" ] && { printf '%s' "$PLUGIN_VERSION"; return 0; }
  [ -f "$PLUGIN_JSON" ] || { echo "render.sh: $PLUGIN_JSON_REL does not exist, and a template needs the plugin version from it" >&2; return 1; }
  local v=""
  if command -v jq >/dev/null 2>&1; then
    v="$(jq -r '.version // empty' "$PLUGIN_JSON" 2>/dev/null)"
  else
    v="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$PLUGIN_JSON" 2>/dev/null | head -1)"
  fi
  [ -n "$v" ] || { echo "render.sh: $PLUGIN_JSON_REL declares no non-empty .version" >&2; return 1; }
  PLUGIN_VERSION="$v"
  printf '%s' "$PLUGIN_VERSION"
}

# fill_line <text> -> FILLED, the text with each placeholder it holds replaced; nonzero when its source cannot answer.
# Bash's own replacement rather than sed: a value is arbitrary text, and `&` or `|` in it would be a sed metacharacter.
# A phrase is its constant's one-line single-quoted value, read as text: no library is sourced to render a page.
fill_line() {
  local version how fp
  FILLED="$1"
  if [ "${FILLED#*$VERSION_PLACEHOLDER}" != "$FILLED" ]; then
    version="$(plugin_version)" || return 1
    FILLED="${FILLED//$VERSION_PLACEHOLDER/$version}"
  fi
  if [ "${FILLED#*$HOW_PLACEHOLDER}" != "$FILLED" ]; then
    how="$(sed -n "s/^PLAN_EDIT_HOW='\([^']*\)'\$/\1/p" "$PLAN_LIB" 2>/dev/null | head -1)"
    [ -n "$how" ] || { echo "render.sh: $PLAN_LIB_REL declares no PLAN_EDIT_HOW, and a page needs the phrase from it" >&2; return 1; }
    FILLED="${FILLED//$HOW_PLACEHOLDER/$how}"
  fi
  if [ "${FILLED#*$FP_TOKEN}" != "$FILLED" ]; then
    fp="$(sed -n "s/^FIRST_PRINCIPLES='\([^']*\)'\$/\1/p" "$OPINION_LIB" 2>/dev/null | head -1)"
    [ -n "$fp" ] || { echo "render.sh: $OPINION_LIB_REL declares no FIRST_PRINCIPLES, and a page needs the question from it" >&2; return 1; }
    FILLED="${FILLED//$FP_TOKEN/$fp}"
  fi
}

# Digest one file with shasum or sha256sum; nothing else, so doctor can reproduce it.
sha256_of() {  # <file>
  local out
  if command -v shasum >/dev/null 2>&1; then
    out="$(shasum -a 256 "$1")" || return 1
  elif command -v sha256sum >/dev/null 2>&1; then
    out="$(sha256sum "$1")" || return 1
  else
    return 1
  fi
  echo "${out%% *}"
}

# plugin_rel <repo-relative-output-path> -> the same file's path from the plugin root.
plugin_rel() {
  case "$1" in
    payload/*) printf '%s' "${1#payload/}" ;;
    *)         printf '%s' "$1" ;;
  esac
}

# The manifest bytes on stdout, for the staging directory and the newline-separated output
# paths in render order.
manifest_of_rendered() {  # <staging-dir> <rel-paths, newline separated>
  local dir="$1" rels="$2" rel digest
  echo "# GENERATED — sha256 of every rendered plugin file, plugin-root-relative."
  echo "# Written by agents-src/render.sh alongside the finals themselves; regenerate with"
  echo "# \`bash agents-src/render.sh\`. /bionic:doctor reads it to report whether an installed"
  echo "# machine's rendered files are stock or locally modified."
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    digest="$(sha256_of "$dir/$rel")" || return 1
    printf '%s  %s\n' "$digest" "$(plugin_rel "$rel")"
  done <<EOF
$rels
EOF
}

# generated_header <template-path-relative-to-the-repo>
#
# Chosen by where the output ships. A command file names no script: suites hold every
# `.sh` token in payload/commands/*.md to a ${CLAUDE_PLUGIN_ROOT} invocation.
generated_header() {
  case "$1" in
    agents-src/templates/skills/canonical-sdlc/steps/* | \
    agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl | \
    agents-src/templates/skills/canonical-sdlc/dispatch.md.tmpl | \
    agents-src/templates/auditor.md.tmpl | agents-src/templates/critic.md.tmpl | \
    agents-src/templates/implementor.md.tmpl | agents-src/templates/researcher.md.tmpl | \
    agents-src/templates/senior-implementor.md.tmpl | agents-src/templates/test-runner.md.tmpl)
      # One line: these files have byte caps, and --check goes red on a hand edit anyway.
      cat <<EOF
<!-- GENERATED FILE — DO NOT EDIT. Rendered by agents-src/render.sh from $1. -->
EOF
      ;;
    agents-src/templates/commands/*)
      cat <<EOF
<!-- GENERATED FILE — DO NOT EDIT.
     Rendered from $1 and the shared blocks in
     agents-src/blocks/. Edit those, then re-render; the render check goes red whenever
     this file and its sources disagree. -->
EOF
      ;;
    *)
      cat <<EOF
<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by agents-src/render.sh from $1 and the shared
     blocks in agents-src/blocks/. Edit those, then re-run \`bash agents-src/render.sh\`. -->
EOF
      ;;
  esac
}

# render_one <template-path> <template-path-relative-to-the-repo> → rendered bytes on
# stdout; nonzero, with a reason on stderr, when the template is missing, names a block
# that does not exist, or carries no header directive.
render_one() {
  local tmpl="$1" tmpl_rel="$2"
  [ -f "$tmpl" ] || { echo "render.sh: no template at $tmpl" >&2; return 1; }

  local line name upper block saw_header=0 FILLED
  local role role_tmpl role_model role_effort role_what
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "<!-- GENERATED-HEADER -->")
        generated_header "$tmpl_rel"
        saw_header=$((saw_header + 1))
        ;;
      "<!-- AGENT-ROSTER -->")
        # Read from the role templates, not the finals: this run is rewriting the finals,
        # so they would report the previous render.
        for role in $ROLES; do
          role_tmpl="$SRC_DIR/templates/$role.md.tmpl"
          [ -f "$role_tmpl" ] || { echo "render.sh: AGENT-ROSTER wants $role_tmpl" >&2; return 1; }
          role_model="$(awk -F': *' '/^model:/ { print $2; exit }' "$role_tmpl")"
          role_effort="$(awk -F': *' '/^effort:/ { print $2; exit }' "$role_tmpl")"
          # The description's first sentence: what the role is for.
          role_what="$(awk -F': *' '/^description:/ { sub(/^description: */, ""); print; exit }' "$role_tmpl" \
                       | awk -F'\\. ' '{ print $1 }')"
          [ -n "$role_model" ] && [ -n "$role_effort" ] && [ -n "$role_what" ] || {
            echo "render.sh: $role.md.tmpl is missing model, effort or description" >&2; return 1; }
          printf '| `%s` | %s · %s | %s |\n' "$role" "$role_model" "$role_effort" "$role_what"
        done
        ;;
      "<!-- INJECT: "*" -->")
        name="${line#<!-- INJECT: }"; name="${name% -->}"
        block="$BLOCK_DIR/$name.md"
        [ -f "$block" ] || { echo "render.sh: $tmpl_rel injects '$name' but $block does not exist" >&2; return 1; }
        upper="$(printf '%s' "$name" | tr '[:lower:]' '[:upper:]')"
        printf '<!-- %s-BEGIN -->\n' "$upper"
        # The printf restores one trailing newline, so a block renders the same bytes
        # with or without a trailing blank line.
        fill_line "$(cat "$block")" || return 1
        printf '%s\n' "$FILLED"
        printf '<!-- %s-END -->\n' "$upper"
        ;;
      *)
        fill_line "$line" || return 1
        printf '%s\n' "$FILLED"
        ;;
    esac
  done < "$tmpl"

  case "$saw_header" in
    1) ;;
    0) echo "render.sh: $tmpl_rel has no <!-- GENERATED-HEADER --> directive" >&2; return 1 ;;
    *) echo "render.sh: $tmpl_rel has $saw_header GENERATED-HEADER directives (want exactly 1)" >&2; return 1 ;;
  esac
  return 0
}

MODE="write"
ARCHIVE="no"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --check)   MODE="check" ;;
    # No write form: writing the tree's finals from HEAD would discard its source edits.
    --archive) MODE="check"; ARCHIVE="yes" ;;
    -h|--help)
      awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "${BASH_SOURCE[0]}"
      exit 0 ;;
    *) die "unknown argument '$1' (want --check, --archive, or no argument to write)" ;;
  esac
  shift
done

# THE ARCHIVE ROOT: tracked files at HEAD, the bytes a clone gets. Rendering from it while
# diffing against this tree shows a render input that is not in HEAD.
ARCH=""
if [ "$ARCHIVE" = yes ]; then
  command -v git >/dev/null 2>&1 || die "--archive needs git on PATH"
  git -C "$REPO_DIR" rev-parse --verify HEAD >/dev/null 2>&1 \
    || die "--archive needs a git work tree with a commit at HEAD ($REPO_DIR)"
  ARCH="$(mktemp -d)" || die "cannot create a temp directory for the archive"
  # Two steps, not a pipe: under pipefail a tar that succeeds on a truncated stream would
  # hide an archive failure.
  git -C "$REPO_DIR" archive --format=tar -o "$ARCH/HEAD.tar" HEAD \
    || { rm -rf "$ARCH"; die "git archive HEAD failed in $REPO_DIR"; }
  tar -xf "$ARCH/HEAD.tar" -C "$ARCH" \
    || { rm -rf "$ARCH"; die "cannot unpack the archive of HEAD into $ARCH"; }
  rm -f "$ARCH/HEAD.tar"
  SRC_ROOT="$ARCH"
  derive_roots
fi

[ -d "$BLOCK_DIR" ] || die "no blocks directory at $BLOCK_DIR"
for unit in $RENDER_UNITS; do
  [ -d "$SRC_ROOT/${unit%%|*}" ] || die "no templates directory at $SRC_ROOT/${unit%%|*}"
  [ -d "$OUT_ROOT/${unit##*|}" ] || die "no output directory at $OUT_ROOT/${unit##*|}"
done

WORK="$(mktemp -d)" || die "cannot create a temp directory"
trap 'rm -rf "$WORK" ${ARCH:+"$ARCH"}' EXIT

RC=0
STALE=""
# Every output path rendered, in order: the manifest's row order.
RENDERED_RELS=""

# render.sh is a render input too, but --archive runs this copy on disk. Under --archive
# the running script is compared with its committed copy.
if [ "$ARCHIVE" = yes ]; then
  SELF_REL="agents-src/render.sh"
  if [ ! -f "$ARCH/$SELF_REL" ]; then
    echo "render.sh: $SELF_REL is missing from git archive HEAD (uncommitted new script?)" >&2
    STALE="$STALE $SELF_REL"; RC=1
  elif ! cmp -s "$SELF_DIR/render.sh" "$ARCH/$SELF_REL"; then
    echo "── $SELF_REL differs from its committed copy at HEAD ──" >&2
    echo "  this run of render.sh is not the render.sh that HEAD carries, so this archive" >&2
    echo "  check exercised an uncommitted renderer instead of comparing against it." >&2
    STALE="$STALE $SELF_REL"; RC=1
  fi
fi

for unit in $RENDER_UNITS; do
  tmpl_dir="${unit%%|*}"
  out_dir="${unit##*|}"
  mkdir -p "$WORK/$out_dir" || { echo "render.sh: cannot stage $out_dir" >&2; RC=1; continue; }

  # maxdepth 1: the role unit's directory holds the other units' directories, which a
  # recursive glob would render twice. A deeper unit names its own directory in the table.
  while IFS= read -r tmpl; do
    [ -f "$tmpl" ] || continue
    base="$(basename "$tmpl")"; base="${base%.md.tmpl}"

    # The role unit's flat glob would render a stray template as a phantom role file;
    # only a template that names a role in $ROLES renders.
    if [ "$tmpl_dir" = "agents-src/templates" ]; then
      case " $ROLES " in
        *" $base "*) ;;
        *) continue ;;
      esac
    fi

    rel="$out_dir/$base.md"

    if ! render_one "$tmpl" "$tmpl_dir/$base.md.tmpl" > "$WORK/$rel"; then
      RC=1
      continue
    fi
    RENDERED_RELS="${RENDERED_RELS}${rel}
"

    if [ "$MODE" = check ]; then
      if [ ! -f "$OUT_ROOT/$rel" ]; then
        echo "render.sh: $rel does not exist (the template renders, nothing committed)" >&2
        STALE="$STALE $rel"; RC=1
      elif ! diff -u "$OUT_ROOT/$rel" "$WORK/$rel" > "$WORK/$out_dir/$base.diff" 2>&1; then
        echo "── $rel differs from a fresh render ──"
        sed -e "s|$WORK/|<rendered>/|" -e "s|$OUT_ROOT/||" "$WORK/$out_dir/$base.diff"
        STALE="$STALE $rel"; RC=1
      fi
    else
      cp "$WORK/$rel" "$OUT_ROOT/$rel" || { echo "render.sh: cannot write $rel" >&2; RC=1; }
    fi
  done < <(printf '%s\n' "$SRC_ROOT/$tmpl_dir"/*.md.tmpl | sort -f)
done

# Skipped when a render failed: a partial manifest would report a healthy machine as
# modified.
MANIFEST_STALE=no
if [ "$RC" = 0 ]; then
  if ! manifest_of_rendered "$WORK" "$RENDERED_RELS" > "$WORK/rendered.sha256"; then
    echo "render.sh: cannot compute checksums (no shasum or sha256sum on PATH)" >&2
    RC=1
  elif [ "$MODE" = check ]; then
    if [ ! -f "$MANIFEST" ]; then
      echo "render.sh: $MANIFEST_REL does not exist (the finals render, no manifest is committed)" >&2
      MANIFEST_STALE=yes; RC=1
    elif ! diff -u "$MANIFEST" "$WORK/rendered.sha256" > "$WORK/manifest.diff" 2>&1; then
      echo "── $MANIFEST_REL differs from a fresh render ──"
      sed -e "s|$WORK/|<rendered>/|" -e "s|$MANIFEST|$MANIFEST_REL|" "$WORK/manifest.diff"
      MANIFEST_STALE=yes; RC=1
    fi
  else
    # The manifest's directory is an output; a tree never rendered may lack it.
    if mkdir -p "${MANIFEST%/*}" 2>/dev/null && cp "$WORK/rendered.sha256" "$MANIFEST"; then
      :
    else
      echo "render.sh: cannot write $MANIFEST_REL" >&2
      RC=1
    fi
  fi
fi

if [ "$MODE" = check ]; then
  if [ "$RC" = 0 ]; then
    if [ "$ARCHIVE" = yes ]; then
      echo "render.sh --check --archive: every rendered final matches a render of git archive HEAD, and so does the manifest"
    else
      echo "render.sh --check: every rendered final matches a fresh render, and so does the manifest"
    fi
  else
    [ "$MANIFEST_STALE" = yes ] && STALE="$STALE $MANIFEST_REL"
    if [ "$ARCHIVE" = yes ]; then
      echo "render.sh --check --archive: NOT REPRODUCIBLE FROM HEAD —${STALE:- (render failure)}" >&2
      echo "  the file in this tree is not what a render of \`git archive HEAD\` produces, so a" >&2
      echo "  clone would not reproduce it. Some render input is missing from HEAD — untracked," >&2
      echo "  gitignored, or unstaged — or a final was committed without its source." >&2
      echo "  Repair: commit every render input (git status --porcelain agents-src), then" >&2
      echo "  bash agents-src/render.sh and commit the finals with them." >&2
    else
      echo "render.sh --check: STALE —${STALE:- (render failure)}" >&2
      echo "  the committed file is not the render of the committed source. Either a final was" >&2
      echo "  edited directly, a block/template was edited without re-rendering, or the manifest" >&2
      echo "  was not refreshed with the finals." >&2
      echo "  Repair: bash agents-src/render.sh — then commit the finals with the sources." >&2
    fi
  fi
else
  [ "$RC" = 0 ] && echo "render.sh: rendered every final and refreshed $MANIFEST_REL"
fi

exit "$RC"
