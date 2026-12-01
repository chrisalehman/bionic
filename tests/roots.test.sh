#!/bin/bash
# tests/roots.test.sh — payload/scripts/lib/roots.sh: one resolver per root, and the consumers that move when a root moves.
#
#   §1a  the project's roots: default, override, absolute override.
#   §1b  the machine's roots.
#   §1c  config_value is the one reader, and docs_root goes through it.
#   §1d  the output contract: absolute at source time, one trailing newline.
#   §1e  docs_tracked: the project's tracked home, and where a record is promoted.
#   §2b  hooks/stop-check.sh resolves a contracted path under docs-root:.
#   §2c  the governing-skill hook scaffolds under docs-root:.
#   §2d  doctor's active-run row reads the same root.
#   §3   the promote verb copies a durable record into the tracked home.
#   §PROMOTE-TREE  promote writes under the checkout the verb runs in, not the main one.
#   §DOCSPATH  docs_path reads a record spelled from the project root or the docs root; adopt and the review proof find it either way.
# One config change moves every consumer (§2b to §2d): a fixture project sets `docs-root: alt`, and the plan search, doctor's active-run row,
# stop-check's contracted-path resolution and the governing-skill hook's scaffold must all land under `alt/`.
# The hooks run from a planted tree (hooks/ beside scripts/lib/), because the loader's first candidate is `$(dirname "$0")/../scripts/lib` and a lone hook would heal to the installed plugin.
#
# Usage: bash tests/roots.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
# The shared builders are used because stop-check resolves a target against the live set and roster row first.
. "$(dirname "$0")/lib/live-answer.sh"
. "$BIONIC_SCRIPTS_DIR/lib/roster.sh"
. "$(dirname "$0")/lib/roster-row.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB_DIR="$REPO_ROOT/payload/scripts/lib"
LIB="$LIB_DIR/roots.sh"
HOOKS_SRC="$REPO_ROOT/hooks"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/roots-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

export HOME="$SANDBOX/home"
export CLAUDE_CONFIG_DIR="$SANDBOX/cfg"
mkdir -p "$HOME" "$CLAUDE_CONFIG_DIR"
unset CLAUDE_CODE_SESSION_ID
unset BIONIC_CLAUDE_HOME BIONIC_PLUGIN_ROOT CLAUDE_PLUGIN_ROOT 2>/dev/null || true

# call <fn> <args...> — the library in a child shell, so no row is answered by a function an earlier row left defined.
call() {
  local fn="$1"; shift
  bash -c '. "$1" || exit 1; fn="$2"; shift 2; "$fn" "$@"' _ "$LIB" "$fn" "$@" 2>"$SANDBOX/.err"
}

# contains <haystack> <needle> -> yes|no; a function because bash 3.2 mis-parses a `case` inside a command substitution.
contains() {
  case "$1" in
    *"$2"*) printf 'yes' ;;
    *)      printf 'no'  ;;
  esac
}

section "1a — the project's roots: default, override, absolute override"

P="$SANDBOX/p1"; mkdir -p "$P/.bionic"

expect_eq "bionic_root is <root>/.bionic"          "$P/.bionic"      "$(call bionic_root "$P")"
expect_eq "tmp_root is <root>/.bionic/tmp"          "$P/.bionic/tmp"  "$(call tmp_root "$P")"
expect_eq "docs_root defaults to <root>/.bionic/docs" "$P/.bionic/docs" "$(call docs_root "$P")"

printf 'docs-root: alt\n' > "$P/.bionic/config.yaml"
expect_eq "docs_root: a relative docs-root: joins onto the project" "$P/alt" "$(call docs_root "$P")"

printf 'docs-root: /srv/elsewhere\n' > "$P/.bionic/config.yaml"
expect_eq "docs_root: an absolute docs-root: passes through unchanged" "/srv/elsewhere" \
  "$(call docs_root "$P")"

printf '  docs-root:   alt2  \n' > "$P/.bionic/config.yaml"
expect_eq "docs_root: indentation and trailing space, through the one reader" \
  "$P/alt2" "$(call docs_root "$P")"
printf 'docs-root: "alt3"\n' > "$P/.bionic/config.yaml"
expect_eq "docs_root: a quoted value comes back unquoted" "$P/alt3" "$(call docs_root "$P")"
# The shared wart, pinned: the quote strip runs before the trailing-space trim, so a quoted value with a trailing space keeps its closing quote.
printf 'docs-root: "alt4" \n' > "$P/.bionic/config.yaml"
expect_eq "docs_root: a quoted value with a trailing space keeps its closing quote" \
  "$P/alt4\"" "$(call docs_root "$P")"

rm -f "$P/.bionic/config.yaml"
expect_eq "docs_root: the config file removed -> back to the default" "$P/.bionic/docs" \
  "$(call docs_root "$P")"

expect_eq "archive_root defaults to \$HOME/bionic-archive" "$HOME/bionic-archive" \
  "$(call archive_root "$P")"
printf 'archive-root: /vol/arch\n' > "$P/.bionic/config.yaml"
expect_eq "archive_root: an absolute archive-root: stands" "/vol/arch" "$(call archive_root "$P")"
printf 'archive-root: ../arch\n' > "$P/.bionic/config.yaml"
expect_eq "archive_root: a relative one joins onto the project, docs_root's rule" \
  "$P/../arch" "$(call archive_root "$P")"
rm -f "$P/.bionic/config.yaml"

section "1b — the machine's roots"

expect_eq "claude_home follows CLAUDE_CONFIG_DIR" "$CLAUDE_CONFIG_DIR" "$(call claude_home)"
expect_eq "…and BIONIC_CLAUDE_HOME wins over it" "$SANDBOX/override" \
  "$(BIONIC_CLAUDE_HOME="$SANDBOX/override" call claude_home)"
expect_eq "transcripts_dir is claude_home's projects/ directory" "$CLAUDE_CONFIG_DIR/projects" \
  "$(call transcripts_dir)"
expect_eq "…and it moves with claude_home, never independently" "$SANDBOX/override/projects" \
  "$(BIONIC_CLAUDE_HOME="$SANDBOX/override" call transcripts_dir)"

expect_eq "plugin_root is the payload root two levels above the library" \
  "$(cd "$LIB_DIR/../.." && pwd -P)" "$(call plugin_root)"
expect_eq "…and BIONIC_PLUGIN_ROOT overrides it" "/opt/bionic" \
  "$(BIONIC_PLUGIN_ROOT=/opt/bionic call plugin_root)"
expect_eq "…and CLAUDE_PLUGIN_ROOT does too" "/opt/from-cli" \
  "$(CLAUDE_PLUGIN_ROOT=/opt/from-cli call plugin_root)"

GITP="$SANDBOX/gitp"
mkdir -p "$GITP"
( cd "$GITP" && git init -q . && git config user.email t@t && git config user.name t \
  && printf 'x\n' > f && git add f && git commit -qm init ) >/dev/null 2>&1
expect_eq "worktree_root in the main checkout is the main checkout" "$(cd "$GITP" && pwd -P)" \
  "$(call worktree_root "$GITP")"
( cd "$GITP" && git worktree add -q -b wtb "$GITP/.wt/one" HEAD ) >/dev/null 2>&1
expect_eq "worktree_root from INSIDE a linked worktree is still the main checkout" \
  "$(cd "$GITP" && pwd -P)" "$(call worktree_root "$GITP/.wt/one")"
# Paired negative: --show-toplevel in the same place answers with the linked tree.
expect_ne "…which is exactly what --show-toplevel answers differently" \
  "$(cd "$GITP" && pwd -P)" "$(cd "$GITP/.wt/one" && git rev-parse --show-toplevel)"
expect_eq "worktree_root outside a repository exits non-zero" "1" \
  "$(call worktree_root "$SANDBOX/home" >/dev/null 2>&1; echo $?)"

section "1d — the output contract: absolute at source time, one trailing newline"
# plugin_root's fallback resolves its self-locator at source time, so a `cd` after a relative source does not give `/`.
# Every resolver prints one trailing newline (`printf '%s\n'`), which `$( )` hides, so the rows below read without command substitution.

# The relative-source drive: `cd` into the library's directory, source `./roots.sh`, leave, ask; the answer equals the absolute-source one.
expect_eq "plugin_root survives a relative source followed by a cd" \
  "$(cd "$LIB_DIR/../.." && pwd -P)" \
  "$( /bin/bash -c 'unset BIONIC_PLUGIN_ROOT CLAUDE_PLUGIN_ROOT
                    cd "$1" || exit 1
                    . ./roots.sh || exit 1
                    cd / || exit 1
                    plugin_root' _ "$LIB_DIR" 2>/dev/null )"

# Paired negative: the same drive against a copy two directories deeper answers with that copy's payload root.
DEEP="$SANDBOX/deep/payload/scripts/lib"
mkdir -p "$DEEP"
cp "$LIB_DIR/roots.sh" "$LIB_DIR/root.sh" "$LIB_DIR/loader.sh" "$DEEP/"
expect_eq "…and it is genuinely the SOURCED file's location, not a constant" \
  "$SANDBOX/deep/payload" \
  "$( /bin/bash -c 'unset BIONIC_PLUGIN_ROOT CLAUDE_PLUGIN_ROOT
                    cd "$1" || exit 1
                    . ./roots.sh || exit 1
                    cd / || exit 1
                    plugin_root' _ "$DEEP" 2>/dev/null )"

# trailing_nl <fn> <args...> -> yes|no, without `$( )` near the resolver's output, which strips the byte under test.
trailing_nl() {
  local fn="$1"; shift
  bash -c '. "$1" || exit 1; fn="$2"; shift 2; "$fn" "$@"' _ "$LIB" "$fn" "$@" \
    >"$SANDBOX/.nl" 2>/dev/null
  if [ ! -s "$SANDBOX/.nl" ]; then printf 'empty'; return 0; fi
  case "$(tail -c 1 "$SANDBOX/.nl" | od -An -tu1 | tr -d ' ')" in
    10) printf 'yes' ;;
    *)  printf 'no'  ;;
  esac
}

NLP="$SANDBOX/nlproj"; mkdir -p "$NLP/.bionic"
expect_eq "bionic_root ends with one newline"     "yes" "$(trailing_nl bionic_root "$NLP")"
expect_eq "docs_root ends with one newline"       "yes" "$(trailing_nl docs_root "$NLP")"
expect_eq "tmp_root ends with one newline"        "yes" "$(trailing_nl tmp_root "$NLP")"
expect_eq "archive_root ends with one newline"    "yes" "$(trailing_nl archive_root "$NLP")"
expect_eq "config_value ends with one newline"    "yes" "$(trailing_nl config_value "$NLP" nope dflt)"
expect_eq "claude_home ends with one newline"     "yes" "$(trailing_nl claude_home)"
expect_eq "transcripts_dir ends with one newline" "yes" "$(trailing_nl transcripts_dir)"
expect_eq "plugin_root ends with one newline"     "yes" "$(trailing_nl plugin_root)"

expect_eq "…with BIONIC_PLUGIN_ROOT set" "yes" \
  "$(BIONIC_PLUGIN_ROOT=/opt/bionic trailing_nl plugin_root)"
expect_eq "…with CLAUDE_PLUGIN_ROOT set" "yes" \
  "$(CLAUDE_PLUGIN_ROOT=/opt/from-cli trailing_nl plugin_root)"

expect_eq "claude_home's VALUE is untouched by the newline rule" "$CLAUDE_CONFIG_DIR" \
  "$(call claude_home)"
expect_eq "…and transcripts_dir's" "$CLAUDE_CONFIG_DIR/projects" "$(call transcripts_dir)"

section "1c — config_value is the one reader, and docs_root goes through it"

C="$SANDBOX/cfgroot"; mkdir -p "$C/.bionic"
printf 'docs-root: dd\nlive-window: 30d\n' > "$C/.bionic/config.yaml"
expect_eq "config_value reads docs-root: itself" "dd" "$(call config_value "$C" docs-root "")"
expect_eq "…and docs_root returns exactly that, joined" "$C/dd" "$(call docs_root "$C")"
expect_eq "…and another key from the same file" "30d" "$(call config_value "$C" live-window 7d)"
expect_eq "config_value: a missing key is the default" "7d" "$(call config_value "$C" nope 7d)"

section "1e — docs_tracked: the project's tracked home, and where a record is promoted"
# promote_target refuses a plan, a log, a run's record, or a home under the state directory.

T="$SANDBOX/tracked"; mkdir -p "$T/.bionic"
expect_eq "docs_tracked defaults to <root>/docs" "$T/docs" "$(call docs_tracked "$T")"
printf 'docs-tracked: handbook\n' > "$T/.bionic/config.yaml"
expect_eq "docs_tracked: a relative docs-tracked: joins onto the project" "$T/handbook" \
  "$(call docs_tracked "$T")"
rm -f "$T/.bionic/config.yaml"

TS="$T/.bionic/docs"
expect_eq "promote_target: an ADR lands under adrs/ with its own name" \
  "$T/docs/adrs/adr-007-one-door.md" \
  "$(call promote_target "$T" adr "$TS/adrs/epic-99/adr-007-one-door.md")"
expect_eq "promote_target: a design's name drops its run-number prefix" \
  "$T/docs/designs/tidy.spec.md" \
  "$(call promote_target "$T" design "$TS/specs/epic-99/wave-03-tidy.spec.md")"
expect_eq "promote_target: a requirement lands under requirements/" \
  "$T/docs/requirements/tidy.requirements.md" \
  "$(call promote_target "$T" requirement "$TS/specs/epic-99/wave-03-tidy.requirements.md")"

expect_eq "promote_target: the kind plan is refused, and names no target" "1|" \
  "$(out="$(call promote_target "$T" plan "$TS/plans/epic-99/wave-03-tidy.plan.md")"; echo "$?|$out")"
expect_eq "promote_target: a plan file under a durable kind is refused" "1|" \
  "$(out="$(call promote_target "$T" design "$TS/plans/epic-99/wave-03-tidy.plan.md")"; echo "$?|$out")"
expect_eq "promote_target: a log is refused" "1|" \
  "$(out="$(call promote_target "$T" design "$T/build.log")"; echo "$?|$out")"
expect_eq "promote_target: a run's record, a handoff among them, is refused" "1|" \
  "$(out="$(call promote_target "$T" design "$TS/record/handoffs/2026-01-01-x.md")"; echo "$?|$out")"
expect_eq "promote_target: an ADR's kind holds ADRs only" "1|" \
  "$(out="$(call promote_target "$T" adr "$TS/specs/epic-99/wave-03-tidy.spec.md")"; echo "$?|$out")"

printf 'docs-tracked: .bionic/kept\n' > "$T/.bionic/config.yaml"
expect_eq "promote_target: a tracked home under .bionic/ is refused" "1|" \
  "$(out="$(call promote_target "$T" adr "$TS/adrs/epic-99/adr-007-one-door.md")"; echo "$?|$out")"
rm -f "$T/.bionic/config.yaml"

setup_section "2 — one config change moves EVERY consumer (AC-N1.3)"

PLANT="$SANDBOX/plant"
mkdir -p "$PLANT/hooks" "$PLANT/scripts/lib"
cp "$HOOKS_SRC"/*.sh "$PLANT/hooks/" 2>/dev/null
cp "$HOOKS_SRC"/hooks.json "$PLANT/hooks/" 2>/dev/null
cp "$LIB_DIR"/*.sh "$PLANT/scripts/lib/" 2>/dev/null

# The fixture project has `docs-root: alt` with every artifact under `alt/`; a consumer that hard-codes the default finds an empty tree.
PROJ="$SANDBOX/proj"
mkdir -p "$PROJ/.bionic/tmp" "$PROJ/alt/plans/epic-99" "$PROJ/alt/record"
printf 'docs-root: alt\n' > "$PROJ/.bionic/config.yaml"
plan_fixture "$PROJ/alt/plans/epic-99/wave-01.plan.md" wave > /dev/null
printf 'progress\n' > "$PROJ/alt/record/s99.md"

# The observing session: stop-check resolves a typed target against the transcript's ListAgents answer and the roster row first.
PROJ_SID="rootssid1"
PROJ_SLUG="$(printf '%s' "$PROJ" | sed 's/[^a-zA-Z0-9]/-/g')"
mkdir -p "$CLAUDE_CONFIG_DIR/projects/$PROJ_SLUG"
{
  jq -nc --arg ts "2026-09-05T00:50:00.000Z" \
    '{type:"user",timestamp:$ts,message:{role:"user",content:"go"}}'
  jq -nc --arg ts "2026-09-05T00:51:00.000Z" \
    '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_01FIXTURELISTAGENTS",name:"ListAgents",input:{}}]}}'
  jq -nc --arg ts "2026-09-05T00:52:23.349Z" --arg b "$(live_answer_body some-agent)" \
    '{type:"user",timestamp:$ts,message:{role:"user",content:[{type:"tool_result",tool_use_id:"toolu_01FIXTURELISTAGENTS",content:$b}]}}'
} > "$CLAUDE_CONFIG_DIR/projects/$PROJ_SLUG/$PROJ_SID.jsonl"
roster_row_fixture status=identified session="$PROJ_SID" name=some-agent \
  agent_id=a0000001 deliverable=record/s99.md > "$PROJ/.bionic/tmp/roster-$PROJ_SID.state"

# The same artifacts under the default root hold different content, so a hard-coding consumer is shown reading the other tree.
mkdir -p "$PROJ/.bionic/docs/plans/epic-00"
cat > "$PROJ/.bionic/docs/plans/epic-00/decoy.plan.md" <<'PLAN'
---
canonical_sdlc_version: 14
---

## SDLC State

current: 4
PLAN

expect_eq "fixture: the planted tree carries the library" "yes" \
  "$([ -r "$PLANT/scripts/lib/roots.sh" ] && echo yes || echo no)"
expect_eq "fixture: the project's docs root resolves to alt/" "$PROJ/alt" \
  "$(call docs_root "$PROJ")"

section "2b — hooks/stop-check.sh resolves a contracted path under docs-root:"
# `record/`-led paths are docs-root-relative; the observable is whether the command found the file under `alt/`.

SC_OUT="$( cd "$PROJ" && CLAUDE_CODE_SESSION_ID="$PROJ_SID" \
  bash "$PLANT/hooks/stop-check.sh" some-agent record/s99.md 2>&1 )"
expect_eq "stop-check found record/s99.md, which exists only under alt/" "yes" \
  "$(contains "$SC_OUT" "deliverables=present:record/s99.md")"
expect_eq "…so it did not resolve against the default root, where nothing is" "no" \
  "$(contains "$SC_OUT" "deliverables=absent:record/s99.md")"

# The fails-when arm: a copy of the hook with the library call replaced by the literal the retired copies spelled.
SC_MUT_DIR="$SANDBOX/stopcheck-mutant"
mkdir -p "$SC_MUT_DIR/hooks" "$SC_MUT_DIR/scripts/lib"
cp "$PLANT/scripts/lib"/*.sh "$SC_MUT_DIR/scripts/lib/"
anchor file hooks/stop-check.sh 'DOCS_ROOT="$(docs_root "$PROJECT_DIR")"'
sed 's|DOCS_ROOT="$(docs_root "$PROJECT_DIR")"|DOCS_ROOT="$PROJECT_DIR/.bionic/docs"|' \
  "$PLANT/hooks/stop-check.sh" > "$SC_MUT_DIR/hooks/stop-check.sh"
expect_eq "the mutant really differs from the shipped hook (the sed landed)" "no" \
  "$(cmp -s "$PLANT/hooks/stop-check.sh" "$SC_MUT_DIR/hooks/stop-check.sh" && echo yes || echo no)"

SC_MUT_OUT="$( cd "$PROJ" && CLAUDE_CODE_SESSION_ID="$PROJ_SID" \
  bash "$SC_MUT_DIR/hooks/stop-check.sh" some-agent record/s99.md 2>&1 )"
expect_eq "…and a hard-coding stop-check reports the SAME deliverable ABSENT" "yes" \
  "$(contains "$SC_MUT_OUT" "deliverables=absent:record/s99.md")"
expect_eq "…so the two rows above do discriminate" "no" \
  "$(contains "$SC_MUT_OUT" "deliverables=present:record/s99.md")"

section "2c — the governing-skill hook SCAFFOLDS under docs-root: (the live defect)"
# The scaffold runs at the hook's single `exit 0`, so the payload is complete and the session id is pinned in the environment as well as the payload.
# Both directions: the configured tree appears, and no default tree is created beside it.

gs_payload() {  # <cwd> <file_path> -> a complete PreToolUse Write payload on stdout
  jq -nc --arg cwd "$1" --arg fp "$2" --arg c "$GS_CONTENT" \
    '{session_id:"rootssid2",hook_event_name:"PreToolUse",cwd:$cwd,tool_name:"Write",
      tool_input:{file_path:$fp,content:$c}}'
}

GS_CONTENT='---
canonical_sdlc_version: 14
governing-skill: agent-skills:spec-driven-development
sdlc-step: 1
intent: build
rigor: double
scale: wave
surface_type: cli-plugin
language: bash
has_ui: false
multi_agent: false
deploy_target: n/a
cleanup_on_finish: true
use_worktree: false
model_plan: orchestrator=claude-fable-5-1
---

# Spec

## Goal

One resolver per root, so every hook and script reads the same docs tree.

## Design

One resolver per root; every former copy calls it.
'

GS_PROJ="$SANDBOX/gsproj"
mkdir -p "$GS_PROJ/.bionic/tmp" "$GS_PROJ/alt/specs/epic-99"
printf 'docs-root: alt\n' > "$GS_PROJ/.bionic/config.yaml"
touch "$GS_PROJ/.bionic/tmp/engaged-rootssid2.state"

GS_OUT="$( cd "$GS_PROJ" && CLAUDE_CODE_SESSION_ID=rootssid2 \
  bash "$PLANT/hooks/canonical-sdlc-governing-skill.sh" \
    < <(gs_payload "$GS_PROJ" "$GS_PROJ/alt/specs/epic-99/w.spec.md") 2>&1 )"; GS_ST=$?

expect_eq "the governing-skill hook allowed the fixture write (the scaffold runs at exit 0)" \
  "0" "$GS_ST"
expect_eq "…with nothing on the refusal channel (a refused write scaffolds nothing)" "" "$GS_OUT"
for _leader in specs plans adrs incidents; do
  expect_eq "…scaffolded alt/$_leader, the CONFIGURED tree" "yes" \
    "$([ -d "$GS_PROJ/alt/$_leader" ] && echo yes || echo no)"
done
expect_eq "…and created no .bionic/docs tree the project never asked for" "no" \
  "$([ -d "$GS_PROJ/.bionic/docs" ] && echo yes || echo no)"
expect_eq "…while the two state paths are still the project's own, not the docs root's" "yes" \
  "$([ -d "$GS_PROJ/.bionic/tmp" ] && [ -f "$GS_PROJ/.bionic/.gitignore" ] && echo yes || echo no)"

# A project without the key still gets `.bionic/docs`, so the value moved because of the config and not a swapped literal.
GS_DEF="$SANDBOX/gsdefault"
mkdir -p "$GS_DEF/.bionic/tmp" "$GS_DEF/.bionic/docs/specs/epic-99"
touch "$GS_DEF/.bionic/tmp/engaged-rootssid2.state"
( cd "$GS_DEF" && CLAUDE_CODE_SESSION_ID=rootssid2 \
  bash "$PLANT/hooks/canonical-sdlc-governing-skill.sh" \
    < <(gs_payload "$GS_DEF" "$GS_DEF/.bionic/docs/specs/epic-99/w.spec.md") ) >/dev/null 2>&1
for _leader in specs plans adrs incidents; do
  expect_eq "no docs-root: set -> .bionic/docs/$_leader, exactly as before" "yes" \
    "$([ -d "$GS_DEF/.bionic/docs/$_leader" ] && echo yes || echo no)"
done
expect_eq "…and no stray alt/ tree in a project that never named one" "no" \
  "$([ -d "$GS_DEF/alt" ] && echo yes || echo no)"

section "2d — doctor's active-run row reads the same root"
# Doctor reaches the docs root through `active_run` -> `active_plan` -> `docs_root`.

DOC_OUT="$( cd "$PROJ" && bash "$REPO_ROOT/payload/scripts/doctor.sh" 2>&1 )"
expect_eq "doctor's active-run row names the plan under alt/" "yes" \
  "$(contains "$DOC_OUT" "alt/plans/epic-99/wave-01.plan.md")"
expect_eq "…and not the decoy under the default root" "no" "$(contains "$DOC_OUT" "decoy.plan.md")"

section "3 — the promote verb copies a durable record into the tracked home"
# The file is in the tracked home, byte for byte the record, and a second promotion lands at the same path.

mkdir -p "$PLANT/hooks/poker"
cp "$HOOKS_SRC"/poker/*.sh "$PLANT/hooks/poker/" 2>/dev/null
PR="$SANDBOX/promote"
PRD="$PR/.bionic/docs"
mkdir -p "$PRD/adrs/epic-99" "$PRD/specs/epic-99" "$PRD/plans/epic-99"
printf '# ADR-007 — One door\n' > "$PRD/adrs/epic-99/adr-007-one-door.md"
printf '# Tidy, the design\n' > "$PRD/specs/epic-99/wave-03-tidy.spec.md"
printf '# Tidy, the requirements\n' > "$PRD/specs/epic-99/wave-03-tidy.requirements.md"
printf '# Tidy, the plan\n' > "$PRD/plans/epic-99/wave-03-tidy.plan.md"
git -C "$PR" init -q 2>/dev/null

promote() { ( cd "$PR" && bash "$PLANT/hooks/session-poker.sh" promote "$@" ) >"$SANDBOX/.promote.out" 2>&1; }
tracked_list() { ( cd "$PR" && find docs -type f 2>/dev/null | sort | tr '\n' ' ' ); }

promote adr .bionic/docs/adrs/epic-99/adr-007-one-door.md
expect_status "promote adr: exits 0" 0 "$?"
expect_eq "…and the tracked copy is the record, byte for byte" "yes" \
  "$(cmp -s "$PRD/adrs/epic-99/adr-007-one-door.md" "$PR/docs/adrs/adr-007-one-door.md" && echo yes || echo no)"
promote design .bionic/docs/specs/epic-99/wave-03-tidy.spec.md
expect_status "promote design: exits 0" 0 "$?"
promote requirement "$PRD/specs/epic-99/wave-03-tidy.requirements.md"
expect_status "promote requirement, by absolute path: exits 0" 0 "$?"
expect_eq "the tracked home holds the three records, under their kinds" \
  "docs/adrs/adr-007-one-door.md docs/designs/tidy.spec.md docs/requirements/tidy.requirements.md " \
  "$(tracked_list)"

printf '# ADR-007 — One door, amended\n' > "$PRD/adrs/epic-99/adr-007-one-door.md"
promote adr .bionic/docs/adrs/epic-99/adr-007-one-door.md
expect_eq "an edited record promoted again lands at the same path, refreshed" "yes" \
  "$(cmp -s "$PRD/adrs/epic-99/adr-007-one-door.md" "$PR/docs/adrs/adr-007-one-door.md" && echo yes || echo no)"

BEFORE="$(tracked_list)"
promote plan .bionic/docs/plans/epic-99/wave-03-tidy.plan.md
expect_status "promote plan: refused, exit 1" 1 "$?"
expect_eq "…and the tracked home is as it was" "$BEFORE" "$(tracked_list)"

section "PROMOTE-TREE — promote writes where it runs"
# The copy goes to the checkout the verb runs in, not the state home a worktree shares.

mkdir -p "$PR/.worktrees"
printf 'fixture\n' > "$PR/README"
git -C "$PR" add README
git -C "$PR" -c user.name=t -c user.email=t@t commit -q -m fixture
git -C "$PR" worktree add -q "$PR/.worktrees/wt-1" -b wt-1
ln -s "$PR/.bionic" "$PR/.worktrees/wt-1/.bionic"
WT="$(cd "$PR/.worktrees/wt-1" && pwd -P)"
printf '# ADR-008 — Two doors\n' > "$PRD/adrs/epic-99/adr-008-two-doors.md"
promote_in() { local d="$1"; shift; ( cd "$d" && bash "$PLANT/hooks/session-poker.sh" promote "$@" ) >"$SANDBOX/.promote.out" 2>&1; }

# Fails when the verb resolves its target through the state home, so the copy lands in the main
# checkout and the worktree holds none.
promote_in "$WT" adr .bionic/docs/adrs/epic-99/adr-008-two-doors.md
expect_status "AC-4.1: promote from the worktree exits 0" 0 "$?"
expect_eq "AC-4.1: the copy is in the worktree's tracked home, byte for byte" "yes" \
  "$(cmp -s "$PRD/adrs/epic-99/adr-008-two-doors.md" "$WT/docs/adrs/adr-008-two-doors.md" && echo yes || echo no)"
expect_eq "AC-4.1: …and the main checkout's tracked home holds nothing of it" "no" \
  "$([ -e "$PR/docs/adrs/adr-008-two-doors.md" ] && echo yes || echo no)"
# Fails when the success line names no tree, so a reader cannot tell where the copy went.
expect_eq "AC-4.1: the success line names the worktree" "yes" \
  "$(contains "$(cat "$SANDBOX/.promote.out")" "in $WT.")"

# Fails when a docs-root-relative source is read against the worktree's top and refused as no file.
promote_in "$WT" adr adrs/epic-99/adr-008-two-doors.md
expect_status "AC-4.3: a docs-root-relative source from the worktree exits 0" 0 "$?"
expect_eq "AC-4.3: …and the copy still holds the record" "yes" \
  "$(cmp -s "$PRD/adrs/epic-99/adr-008-two-doors.md" "$WT/docs/adrs/adr-008-two-doors.md" && echo yes || echo no)"
# Fails when the source is read against the running checkout's top: a worktree with no .bionic link has no record there.
git -C "$PR" worktree add -q "$PR/.worktrees/wt-2" -b wt-2; WT2="$(cd "$PR/.worktrees/wt-2" && pwd -P)"
promote_in "$WT2" adr adrs/epic-99/adr-008-two-doors.md; WT2_RC=$?
expect_eq "AC-4.3: from a worktree with no .bionic link: exit 0, the copy under its tracked home, none in main" "0|yes|no" \
  "$WT2_RC|$(cmp -s "$PRD/adrs/epic-99/adr-008-two-doors.md" "$WT2/docs/adrs/adr-008-two-doors.md" && echo yes || echo no)|$([ -e "$PR/docs/adrs/adr-008-two-doors.md" ] && echo yes || echo no)"

# Fails when the main-checkout promotion is refused or lands elsewhere.
promote_in "$PR" adr .bionic/docs/adrs/epic-99/adr-008-two-doors.md
expect_status "AC-4.2: promote from the main checkout exits 0" 0 "$?"
expect_eq "AC-4.2: …and the copy lands in the main checkout's tracked home" "yes" \
  "$(cmp -s "$PRD/adrs/epic-99/adr-008-two-doors.md" "$PR/docs/adrs/adr-008-two-doors.md" && echo yes || echo no)"
# Fails when the success line gains a tree clause where the running checkout is the state home.
expect_eq "AC-4.2: …and its success line has no tree clause" "no" \
  "$(contains "$(cat "$SANDBOX/.promote.out")" " in $PR.")"

section "DOCSPATH"
# Last: the poker's prelude takes over the sandbox and the exit trap, so nothing after it reads this suite's own world.
. "$(dirname "$0")/lib/bound-marker.sh"
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
. "$(dirname "$0")/session-poker.prelude.sh"; trap 'cleanup; rm -rf "$SANDBOX"' EXIT
R="$(make_repo dp)"; D="$R/.bionic/docs"; W="$D/record/wave-01-fixture"; mkdir -p "$W"; : > "$W/a.md"
dp() { bash -c '. "$1/root.sh"; docs_path "$2" "$3"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$R" "$1"; }
for sp in .bionic/docs/record/wave-01-fixture/a.md record/wave-01-fixture/a.md; do
  expect_eq "docs_path reads $sp as the file" "$W/a.md" "$(dp "$sp")"
done
expect_eq "a record not yet written, spelled from the docs root, is under it" "$W/y.md" "$(dp record/wave-01-fixture/y.md)"
B="$(git -C "$R" commit -q --allow-empty -m init && git -C "$R" rev-parse HEAD)"
P="$(s42_plan "$R" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${B:0:8}
  branch: wave/01-fixture")"; s42_builds_landed "$P"
git -C "$R" worktree add -q -b wave/01-fixture "$R/.worktrees/01-fixture" "$B" >/dev/null 2>&1
git -C "$R/.worktrees/01-fixture" commit -q --allow-empty -m C1; C="$(git -C "$R/.worktrees/01-fixture" rev-parse HEAD)"
printf 'reviewed: %s..%s\nquestion: evidence\nresult: pass\nscope: piece\n' "${B:0:10}" "$C" > "$W/x.md"
for sp in .bionic/docs/record/wave-01-fixture/x.md record/wave-01-fixture/x.md; do
  new_roster "$R"; roster_row_fixture session="$SID" name=implementor agent_id=a1 subagent_type=implementor >> "$(roster_of "$R")"
  printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=aud agent_id=a2 subagent_type=bionic:auditor files="$sp")" >> "$(roster_of "$R")"
  OS=5f5f5f5f-0000-4000-8000-000000000055; bind_record_session "$P" "$OS" engage; roster_header > "$(roster_of "$R" "$OS")"
  mkrow session="$OS" name=w plan="$P" deliverable="${sp%x.md}a.md" >> "$(roster_of "$R" "$OS")"; poke "$R" adopt
  expect_contains "adopt finds a deliverable spelled $sp" "|deliverable_present=yes|" "$OUT"
  poke "$R" proof-add review record/wave-01-fixture/x.md --question evidence --reader aud
  expect_eq "the review proof finds a record its reader's row spells $sp (exit 0)" 0 "$RC"
  [ "$RC" = 0 ] || printf '%s\n' "$OUT" | head -3
  git -C "$R" checkout -q -- . 2>/dev/null
done

finish
