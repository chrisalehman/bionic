#!/bin/bash
# tests/canonical-sdlc-governing-skill.test.sh — hooks/canonical-sdlc-governing-skill.sh, driven with synthetic Write
# and Edit payloads into temp projects.

set -euo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
# The em dash is three bytes and one column, so the sweep counts columns.
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/width.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/run-log.sh"

HOOK="${BIONIC_HOOKS_DIR}/canonical-sdlc-governing-skill.sh"

cleanup_dirs=()
cleanup() {
  for d in "${cleanup_dirs[@]}"; do
    rm -rf "$d"
  done
}
trap cleanup EXIT

# The fake HOME is a sibling of every project, never a child, so `find "$project"` cannot see it and no write reaches
# the real ~/.claude/logs.
FAKE_HOME=$(mktemp -d)
cleanup_dirs+=("$FAKE_HOME")
# The config home is the fake HOME's own unless a case names one, since an inherited one would move the audit file.
unset BIONIC_CLAUDE_HOME CLAUDE_CONFIG_DIR
# Slug must match hooks/canonical-sdlc-governing-skill.sh audit_path() byte for byte.
slug_for() { printf '%s-%s' "$(basename "$1" | sed 's/[^A-Za-z0-9._-]/-/g')" \
                            "$(printf '%s' "$1" | cksum | cut -d' ' -f1)"; }

# A fixture project is a real git repository at its physical path: the hook takes its root from `git rev-parse
# --git-common-dir`, and macOS's /var is a link to /private/var.
make_project() {
  local dir
  dir=$(cd "$(mktemp -d)" && pwd -P)
  mkdir -p "$dir/.bionic/docs/plans/epic-01-demo"
  mkdir -p "$dir/.bionic/docs/specs/epic-01-demo"
  mkdir -p "$dir/.bionic/docs/adrs/epic-01-demo"
  git -C "$dir" init -q .
  engage "$dir"
  cleanup_dirs+=("$dir")
  echo "$dir"
}

# The marker goes under the artifact's root, where the hook reads it.
GS_SID="5e4d3c2b-1a09-4876-9b5c-4d3e2f1a0b9c"
engage()   { mkdir -p "$1/.bionic/tmp" && : > "$1/.bionic/tmp/engaged-$GS_SID.state"; }

HOOK_VSTDERR=""

# Every refusal is checked for the criterion's shape as it happens; the counters are read in the last section.
GS_E1_SEEN=0; GS_E1_BAD_SHAPE=""; GS_E1_BAD_LINES=""; GS_E1_BAD_COLS=""
GS_E1_RE='^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$'
gs_e1_sweep() {
  [ "$HOOK_EXIT" = "2" ] || return 0
  # The rendered refusal only: the hook also prints a run-resolution line, which is no refusal.
  local _l
  _l=$(printf '%s\n' "$HOOK_STDERR" | /usr/bin/grep '^bionic: ' || true)
  [ -n "$_l" ] || return 0
  GS_E1_SEEN=$((GS_E1_SEEN + 1))
  printf '%s' "$_l" | /usr/bin/grep -qE "$GS_E1_RE" \
    || GS_E1_BAD_SHAPE="${GS_E1_BAD_SHAPE}[$_l] "
  [ "$(printf '%s\n' "$HOOK_STDERR" | /usr/bin/grep -c '^bionic: ')" = "1" ] \
    || GS_E1_BAD_LINES="${GS_E1_BAD_LINES}[$HOOK_STDERR] "
  [ "$(bionic_cols "$_l")" -le 100 ] \
    || GS_E1_BAD_COLS="${GS_E1_BAD_COLS}[$_l] "
}

run_write() {
  local file_path="$1" content="$2"
  local input
  # The session id in the environment agrees with the payload, or the hook looks for a marker no fixture wrote.
  input=$(jq -n \
    --arg p "$file_path" \
    --arg c "$content" \
    --arg s "$GS_SID" \
    '{session_id: $s, tool_name: "Write", tool_input: {file_path: $p, content: $c}}')
  local tmp_err
  tmp_err=$(mktemp)
  if HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" bash "$HOOK" <<< "$input" >/dev/null 2>"$tmp_err"; then
    HOOK_EXIT=0
  else
    HOOK_EXIT=$?
  fi
  HOOK_STDERR=$(cat "$tmp_err")
  gs_e1_sweep
  # Again with BIONIC_WALL_VERBOSE=1: $HOOK_VSTDERR is the line plus the detail; the hook writes no state.
  HOOK_VSTDERR=""
  if [ "$HOOK_EXIT" -ne 0 ]; then
    HOOK_VSTDERR=$(HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" BIONIC_WALL_VERBOSE=1 \
      bash "$HOOK" <<< "$input" 2>&1 >/dev/null) || true
  fi
  rm -f "$tmp_err"
}

# run_edit <file> <old_string> <new_string> [replace_all] [interp]
# `interp` names the bash that applies the edit: bash 5.2's `patsub_replacement` reads an unescaped `&` as the match.
run_edit() {
  local file_path="$1" old_str="$2" new_str="$3" all="${4:-false}" interp="${5:-bash}"
  local input
  input=$(jq -n \
    --arg p "$file_path" \
    --arg o "$old_str" \
    --arg n "$new_str" \
    --argjson r "$all" \
    --arg s "$GS_SID" \
    '{session_id: $s, tool_name: "Edit", tool_input: {file_path: $p, old_string: $o, new_string: $n, replace_all: $r}}')
  local tmp_err
  tmp_err=$(mktemp)
  if HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" "$interp" "$HOOK" <<< "$input" >/dev/null 2>"$tmp_err"; then
    HOOK_EXIT=0
  else
    HOOK_EXIT=$?
  fi
  HOOK_STDERR=$(cat "$tmp_err")
  gs_e1_sweep
  HOOK_VSTDERR=""
  if [ "$HOOK_EXIT" -ne 0 ]; then
    HOOK_VSTDERR=$(HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" BIONIC_WALL_VERBOSE=1 \
      "$interp" "$HOOK" <<< "$input" 2>&1 >/dev/null) || true
  fi
  rm -f "$tmp_err"
}

assert_eq() { expect_eq "$1" "$2" "$3"; }

assert_contains() { expect_contains "$1" "$2" "$3"; }

# build_plan [KEY=VALUE...] -> a valid artifact; the keys are intent rigor scale step version mode omit walk regression override
# waived goal, and OMIT drops a line.
build_plan() {
  local intent=build rigor=double scale=wave step=3 version=15 mode="OMIT" omit=" "
  local skill="superpowers:writing-plans"
  local walk="OMIT" regression="OMIT" override="OMIT" waived="OMIT"
  # goal: yes | no | empty — a Goal paragraph, none, or the heading alone.
  local goal=yes
  local arg
  for arg in "$@"; do
    case "$arg" in
      intent=*)  intent="${arg#intent=}" ;;
      rigor=*)   rigor="${arg#rigor=}" ;;
      scale=*)   scale="${arg#scale=}" ;;
      step=*)    step="${arg#step=}" ;;
      version=*) version="${arg#version=}" ;;
      mode=*)    mode="${arg#mode=}" ;;
      omit=*)    omit=" ${arg#omit=} " ;;
      skill=*)   skill="${arg#skill=}" ;;
      walk=*)    walk="${arg#walk=}" ;;
      regression=*) regression="${arg#regression=}" ;;
      override=*) override="${arg#override=}" ;;
      waived=*)  waived="${arg#waived=}" ;;
      goal=*)    goal="${arg#goal=}" ;;
    esac
  done

  local out='---
governing-skill: '"$skill"'
sdlc-step: '"$step"'
epic: epic-01-demo
wave: wave-01-x
'
  [ "$version" = OMIT ] || out+="canonical_sdlc_version: $version"$'\n'
  [ "$mode" = OMIT ]    || out+="mode: $mode"$'\n'
  [ "$intent" = OMIT ]  || out+="intent: $intent"$'\n'
  [ "$rigor" = OMIT ]   || out+="rigor: $rigor"$'\n'
  [ "$scale" = OMIT ]   || out+="scale: $scale"$'\n'
  [ "$walk" = OMIT ]    || out+="walk: $walk"$'\n'
  [ "$regression" = OMIT ] || out+="regression: $regression"$'\n'
  [ "$override" = OMIT ] || out+="$override"$'\n'
  [ "$waived" = OMIT ]   || out+="$waived"$'\n'

  local flags=("surface_type:none" "language:none" "has_ui:false" \
    "multi_agent:false" "deploy_target:none" \
    "model_plan:orchestrator=fable-5-high; exec-complex=opus-fresh; exec-standard=sonnet-fresh; explore=sonnet-fresh" \
    "parallel-budget:writers=8 suites=4 worktrees=32 test_jobs=8 source=probe")
  local kv key val
  for kv in "${flags[@]}"; do
    key="${kv%%:*}"; val="${kv#*:}"
    case "$omit" in *" $key "*) continue ;; esac
    out+="${key}: ${val}"$'\n'
  done
  out+='---
'
  case "$goal" in
    yes)   out+='
## Goal

A concise paragraph describing this fixture'"'"'s goal.
' ;;
    empty) out+='
## Goal
' ;;
    no)    : ;;
  esac
  out+='
# Plan body
'
  printf '%s' "$out"
}

VALID_FRONTMATTER="$(build_plan)"
VALID_DOC_FRONTMATTER="$(build_plan version=14)"

# A spec fixture not about design carries the design wall's waiver.
SPEC_DESIGN_WAIVER='design-waived: test-fixture 2026-08-02 covered by the design-wall cases'
VALID_SPEC_FRONTMATTER="$(build_plan version=14 waived="$SPEC_DESIGN_WAIVER")"

MISSING_FM='# Plan body, no frontmatter
'

EMPTY_GOVERNING='---
governing-skill:
sdlc-step: 3
---
body
'


project=$(make_project)

echo "Write: plan file with valid frontmatter → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/wave-01-x.plan.md" "$VALID_FRONTMATTER"

echo "Write: plan file missing frontmatter → block"
run_write "$project/.bionic/docs/plans/epic-01-demo/wave-01-x.plan.md" "$MISSING_FM"

echo "Write: plan file with empty governing-skill → block"
run_write "$project/.bionic/docs/plans/epic-01-demo/wave-01-x.plan.md" "$EMPTY_GOVERNING"

echo "Write: spec file with valid frontmatter → allow"
run_write "$project/.bionic/docs/specs/epic-01-demo/wave-01-x.spec.md" "$VALID_SPEC_FRONTMATTER"

echo "Write: adr file with valid frontmatter → allow"
run_write "$project/.bionic/docs/adrs/epic-01-demo/adr-001-x.md" "$VALID_DOC_FRONTMATTER"

echo "Write: continuation.md with valid frontmatter → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/continuation.md" "$VALID_DOC_FRONTMATTER"

echo "Write: continuation-checkpoint.md with valid frontmatter → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/continuation-checkpoint.md" "$VALID_DOC_FRONTMATTER"

echo "Write: README.md under plans dir, no frontmatter → allow (not an enforced artifact)"
run_write "$project/.bionic/docs/plans/epic-01-demo/README.md" "# some notes"

echo "Write: .plan.md OUTSIDE any .bionic/-rooted project → allow (hook scope is path-gated)"
outside=$(mktemp -d)
cleanup_dirs+=("$outside")
run_write "$outside/random.plan.md" "$MISSING_FM"

echo "Write: adr-named file under adrs/ missing frontmatter → block"
run_write "$project/.bionic/docs/adrs/epic-01-demo/adr-007-x.md" "$MISSING_FM"

echo "Edit: existing file with valid frontmatter → allow"
existing="$project/.bionic/docs/plans/epic-01-demo/wave-02-y.plan.md"
printf '%s' "$VALID_FRONTMATTER" > "$existing"
run_edit "$existing" "Plan body" "Updated body"

echo "Edit: existing file missing frontmatter → block"
bad="$project/.bionic/docs/plans/epic-01-demo/wave-03-z.plan.md"
printf '%s' "$MISSING_FM" > "$bad"
run_edit "$bad" "Plan body" "Updated body"

echo "Edit: file doesn't exist (Edit would fail anyway) → block"
run_edit "$project/.bionic/docs/plans/epic-01-demo/does-not-exist.plan.md" "x" "y"

echo "Bash tool (non-Write/Edit) → allow"
input=$(jq -n '{tool_name: "Bash", tool_input: {command: "ls"}}')
HOOK_EXIT=0
if ! HOME="$FAKE_HOME" bash "$HOOK" <<< "$input" >/dev/null 2>&1; then
  HOOK_EXIT=$?
fi

# Every canonical_sdlc_version but 14, and 15 for a plan, blocks naming the value found.

project=$(make_project)

for bad_version in 13 12 11 9 2 99 "" "banana" "12.0" "v12"; do
  label="${bad_version:-<empty>}"
  run_write "$project/.bionic/docs/plans/epic-01-demo/unsupported.plan.md" \
    "$(build_plan version="$bad_version")"
  assert_eq "unsupported version '$label' blocks" 2 "$HOOK_EXIT"
  assert_contains "unsupported version '$label' names the value found" \
    "canonical_sdlc_version: '$bad_version'" "$HOOK_VSTDERR"
done

echo "canonical_sdlc_version line absent entirely → block"
run_write "$project/.bionic/docs/plans/epic-01-demo/no-version.plan.md" "$(build_plan version=OMIT)"
assert_eq "absent version blocks" 2 "$HOOK_EXIT"

# No intent × scale cell is barred: every combination that clears the enum and flag checks writes.

project=$(make_project)

echo "valid plan (full triple + flags + model_plan) → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/valid.plan.md" "$(build_plan)"
assert_eq "accepts_valid_plan exit 0" 0 "$HOOK_EXIT"

echo "missing intent → block, error names intent"
run_write "$project/.bionic/docs/plans/epic-01-demo/no-intent.plan.md" "$(build_plan intent=OMIT)"
assert_eq "blocks_missing_intent exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_missing_intent names intent" "intent" "$HOOK_STDERR"

echo "missing rigor → block, error names rigor"
run_write "$project/.bionic/docs/plans/epic-01-demo/no-rigor.plan.md" "$(build_plan rigor=OMIT)"
assert_eq "blocks_missing_rigor exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_missing_rigor names rigor" "rigor" "$HOOK_STDERR"

echo "missing scale → block, error names scale"
run_write "$project/.bionic/docs/plans/epic-01-demo/no-scale.plan.md" "$(build_plan scale=OMIT)"
assert_eq "blocks_missing_scale exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_missing_scale names scale" "scale" "$HOOK_STDERR"

echo "bad intent enum (intent: feature) → block, lists allowed set"
run_write "$project/.bionic/docs/plans/epic-01-demo/bad-intent.plan.md" "$(build_plan intent=feature)"
assert_eq "blocks_bad_intent_enum exit 2" 2 "$HOOK_EXIT"

echo "bad rigor enum (rigor: reviewed) → block, lists allowed set"
run_write "$project/.bionic/docs/plans/epic-01-demo/bad-rigor.plan.md" "$(build_plan rigor=reviewed)"
assert_eq "blocks_bad_rigor_enum exit 2" 2 "$HOOK_EXIT"

echo "bad scale enum (scale: session) → block, lists allowed set"
run_write "$project/.bionic/docs/plans/epic-01-demo/bad-scale.plan.md" "$(build_plan scale=session)"
assert_eq "blocks_bad_scale_enum exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_bad_scale_enum lists allowed" "task|wave|epic" "$HOOK_VSTDERR"

echo "enum substring (intent: rebuild) → block (whole-value equality, not substring)"
run_write "$project/.bionic/docs/plans/epic-01-demo/substr.plan.md" "$(build_plan intent=rebuild)"
assert_eq "blocks_enum_substring exit 2" 2 "$HOOK_EXIT"

echo "mode: present (split-brain) → block, error names mode"
run_write "$project/.bionic/docs/plans/epic-01-demo/mode.plan.md" "$(build_plan mode=autonomous)"
assert_eq "blocks_mode_present exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_mode_present names mode" "mode" "$HOOK_STDERR"

echo "formerly-barred cell bugfix × epic → allow (T9: barred-cell check removed)"
run_write "$project/.bionic/docs/plans/epic-01-demo/bugfix-epic.plan.md" "$(build_plan intent=bugfix scale=epic)"
assert_eq "allows_formerly_barred_bugfix_epic exit 0" 0 "$HOOK_EXIT"

echo "formerly-barred cell spike × epic → allow (T9: barred-cell check removed)"
run_write "$project/.bionic/docs/plans/epic-01-demo/spike-epic.plan.md" "$(build_plan intent=spike scale=epic)"
assert_eq "allows_formerly_barred_spike_epic exit 0" 0 "$HOOK_EXIT"

echo "formerly-barred cell incident-response × epic → allow (T9: barred-cell check removed)"
run_write "$project/.bionic/docs/plans/epic-01-demo/incident-epic.plan.md" "$(build_plan intent=incident-response scale=epic)"
assert_eq "allows_formerly_barred_incident_epic exit 0" 0 "$HOOK_EXIT"

echo "allowed cell build × epic → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/build-epic.plan.md" "$(build_plan intent=build scale=epic)"
assert_eq "allows_build_epic exit 0" 0 "$HOOK_EXIT"

echo "missing a discriminator flag (surface_type) → block"
run_write "$project/.bionic/docs/plans/epic-01-demo/no-flag.plan.md" "$(build_plan omit=surface_type)"
assert_eq "blocks_missing_flag exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_missing_flag names surface_type" "surface_type" "$HOOK_VSTDERR"

echo "missing model_plan → block, error names model_plan"
run_write "$project/.bionic/docs/plans/epic-01-demo/no-mp.plan.md" "$(build_plan omit=model_plan)"
assert_eq "blocks_missing_model_plan exit 2" 2 "$HOOK_EXIT"
assert_contains "blocks_missing_model_plan names model_plan" "model_plan" "$HOOK_VSTDERR"

section "RETIRED-SETTINGS: a plan, a design and a requirements file are written with no line on a worktree or on the cleanup"
# fails-when: use_worktree or cleanup_on_finish is asked of a document, or named among the flags a refusal lists.
echo "a document with neither line, where the old check blocked for missing an opt-in flag → allow"
RS=""
for rs in plans/epic-01-demo/retired.plan.md specs/epic-01-demo/retired.spec.md specs/epic-01-demo/retired.requirements.md; do
  run_write "$project/.bionic/docs/$rs" "$(build_plan waived="$SPEC_DESIGN_WAIVER")"; RS="$RS$HOOK_EXIT"
done
assert_eq "RS-1 AC-32.1 the plan, the design and the requirements file are each written (exit 0 three times)" 000 "$RS"
run_write "$project/.bionic/docs/plans/epic-01-demo/retired.plan.md" "$(build_plan omit=surface_type)"
assert_eq "RS-2 a plan with no surface_type is refused, the refusal listing the five flags owed and neither setting" "2|1|0" \
  "$HOOK_EXIT|$(/usr/bin/grep -c '^Required discriminator flags: surface_type language has_ui multi_agent deploy_target$' <<< "$HOOK_VSTDERR")|$(/usr/bin/grep -cE 'use_worktree|cleanup_on_finish' <<< "$HOOK_VSTDERR")"
section "RETIRED-FIX-POLICY: an old plan, design or requirements file that carries a fix-policy: line is written and edited, whatever its value"
# fails-when: the write hook judges the word of a fix-policy: line, at a Write or at an Edit, on any of the three.
RS=""
for rs in plans/epic-01-demo/old.plan.md specs/epic-01-demo/old.spec.md specs/epic-01-demo/old.requirements.md; do
  for rs_v in ' zz' '' ' S1,S2-on'; do
    run_write "$project/.bionic/docs/$rs" "$(build_plan override="fix-policy:$rs_v" waived="$SPEC_DESIGN_WAIVER")"; RS="$RS$HOOK_EXIT"
  done
done
assert_eq "RS-6 each of the three documents is written with each of the three fix-policy: lines (exit 0 nine times)" 000000000 "$RS"
RS_P="$project/.bionic/docs/plans/epic-01-demo/old-edit.plan.md"; mkdir -p "${RS_P%/*}"; build_plan override='fix-policy: zz' > "$RS_P"
run_edit "$RS_P" 'fix-policy: zz' 'fix-policy: S9,,'
assert_eq "RS-7 an Edit of that line to another word is admitted (exit 0)" 0 "$HOOK_EXIT"
run_edit "$RS_P" 'fix-policy: zz' 'review-cadence: zz'
assert_eq "RS-8 …and an Edit that writes a header word the hook does judge is refused (exit 2)" 2 "$HOOK_EXIT"

# `walk:` may be absent here; present, only `required` and `exempt` are legal.

echo
section "walk: enum (epic-14 AC-3)"

echo "walk: required → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/walk-required.plan.md" \
  "$(build_plan walk=required)"
assert_eq "walk_required exit 0" 0 "$HOOK_EXIT"

echo "walk: exempt → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/walk-exempt.plan.md" \
  "$(build_plan walk=exempt)"
assert_eq "walk_exempt exit 0" 0 "$HOOK_EXIT"

echo "walk: rquired (typo) → block, names both legal values"
run_write "$project/.bionic/docs/plans/epic-01-demo/walk-typo.plan.md" \
  "$(build_plan walk=rquired)"
assert_eq "walk_typo exit 2" 2 "$HOOK_EXIT"
assert_contains "walk_typo names required" "required" "$HOOK_STDERR"
assert_contains "walk_typo names exempt" "exempt" "$HOOK_STDERR"

echo "regression: end → allow; regression: ned (typo) → block, names the legal values; a number of merges → allow; none, or one with a sign → block"
run_write "$project/.bionic/docs/plans/epic-01-demo/regression-end.plan.md" "$(build_plan regression=end)"
assert_eq "regression_end AC-20.4 a plan at regression: end is written (exit 0)" 0 "$HOOK_EXIT"
run_write "$project/.bionic/docs/plans/epic-01-demo/regression-typo.plan.md" "$(build_plan regression=ned)"
assert_eq "regression_typo AC-20.4 a plan at regression: ned is refused (exit 2), naming the value and what it takes" \
  "2|1|1" "$HOOK_EXIT|$(grep -c "invalid regression: 'ned'" <<< "$HOOK_VSTDERR")|$(grep -c 'allowed: yes|no|end|<merges>' <<< "$HOOK_VSTDERR")"
RG_N=""
for v in 3 40 0 -3 3x; do
  run_write "$project/.bionic/docs/plans/epic-01-demo/regression-n.plan.md" "$(build_plan regression=$v)"; RG_N="$RG_N $v:$HOOK_EXIT"
done
assert_eq "regression_number AC-33.6 a number of merges is written (exit 0); zero, a signed one and a word are refused (exit 2)" " 3:0 40:0 0:2 -3:2 3x:2" "$RG_N"

echo "no walk: key → allow (this hook does not demand presence)"
run_write "$project/.bionic/docs/plans/epic-01-demo/walk-absent.plan.md" \
  "$(build_plan)"
assert_eq "walk_absent exit 0" 0 "$HOOK_EXIT"

# CRLF and CR-only artifacts must parse: an exact-match awk misses "---\r", and `tr -d '\r'` makes a CR-only file one
# line.

# ANSI-C quoting puts a real CR in the sed script: BSD sed does not read "\r" in a replacement.
to_crlf() {
  printf '%s' "$1" | sed $'s/$/\r/'
}

# Replaces each \n with a bare \r (no \n remains).
to_cr_only() {
  printf '%s' "$1" | tr '\n' '\r'
}

echo "CRLF plan with full valid frontmatter → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/crlf.plan.md" "$(to_crlf "$(build_plan)")"
assert_eq "crlf_full exit 0" 0 "$HOOK_EXIT"

echo "CRLF plan missing model_plan → block for the RIGHT reason (parses, then flags model_plan)"
run_write "$project/.bionic/docs/plans/epic-01-demo/crlf-no-mp.plan.md" "$(to_crlf "$(build_plan omit=model_plan)")"
assert_eq "crlf_no_mp exit 2" 2 "$HOOK_EXIT"
assert_contains "crlf error names model_plan (not 'missing frontmatter')" "model_plan" "$HOOK_VSTDERR"

echo "CR-only plan with full valid frontmatter → allow"
run_write "$project/.bionic/docs/plans/epic-01-demo/cr-only.plan.md" "$(to_cr_only "$(build_plan)")"
assert_eq "cr_only_full exit 0" 0 "$HOOK_EXIT"

echo "CR-only plan missing model_plan → block for the RIGHT reason"
run_write "$project/.bionic/docs/plans/epic-01-demo/cr-only-no-mp.plan.md" "$(to_cr_only "$(build_plan omit=model_plan)")"
assert_eq "cr_only_no_mp exit 2" 2 "$HOOK_EXIT"
assert_contains "cr-only error names model_plan" "model_plan" "$HOOK_VSTDERR"

echo "CR-only plan with a bad enum → block on the enum, proving the triple parsed"
run_write "$project/.bionic/docs/plans/epic-01-demo/cr-only-enum.plan.md" "$(to_cr_only "$(build_plan intent=feature)")"
assert_eq "cr_only_enum exit 2" 2 "$HOOK_EXIT"

# Floor findings never block: each is appended to $HOME/.claude/logs/<project-slug>/sdlc-audit.md and echoed to
# stderr, exit 0.
audit_file_for() {  # $1=project root → absolute audit-file path under the fake HOME
  printf '%s/.claude/logs/%s/sdlc-audit.md' "$FAKE_HOME" "$(slug_for "$1")"
}
read_audit() {
  local f; f=$(audit_file_for "$1")
  if [ -f "$f" ]; then cat "$f"; else echo ""; fi
}

echo "intent-minimum: incident-response + rigor single → log intent-minimum, exit 0"
project=$(make_project)
run_write "$project/.bionic/docs/plans/epic-01-demo/incident-floor.plan.md" "$(build_plan intent=incident-response rigor=single)"
assert_eq "floor_incident_below_double_logs exit 0" 0 "$HOOK_EXIT"
assert_contains "floor_incident stderr names intent-minimum" "intent-minimum" "$HOOK_STDERR"
assert_contains "floor_incident audit line names intent-minimum" "intent-minimum" "$(read_audit "$project")"
assert_contains "floor_incident audit line carries artifact path" "incident-floor.plan.md" "$(read_audit "$project")"

echo "spike-cap: spike + rigor double → log spike-cap, exit 0"
project=$(make_project)
run_write "$project/.bionic/docs/plans/epic-01-demo/spike-cap.plan.md" "$(build_plan intent=spike rigor=double)"
assert_eq "floor_spike_above_single_logs exit 0" 0 "$HOOK_EXIT"
assert_contains "floor_spike stderr names spike-cap" "spike-cap" "$HOOK_STDERR"
assert_contains "floor_spike audit names spike-cap" "spike-cap" "$(read_audit "$project")"

echo "project-minimum: config rigor-minimum double + plan rigor single → log project-minimum"
project=$(make_project)
printf 'rigor-minimum: double\n' > "$project/.bionic/config.yaml"
run_write "$project/.bionic/docs/plans/epic-01-demo/proj-floor.plan.md" "$(build_plan intent=build rigor=single)"
assert_eq "floor_project_violation_logs exit 0" 0 "$HOOK_EXIT"
assert_contains "floor_project stderr names project-minimum" "project-minimum" "$HOOK_STDERR"
assert_contains "floor_project audit names project-minimum" "project-minimum" "$(read_audit "$project")"

echo "project-minimum satisfied: rigor double meets floor → silent (no audit, no stderr)"
project=$(make_project)
printf 'rigor-minimum: double\n' > "$project/.bionic/config.yaml"
run_write "$project/.bionic/docs/plans/epic-01-demo/proj-ok.plan.md" "$(build_plan intent=build rigor=double)"
assert_eq "floor_project_satisfied_silent exit 0" 0 "$HOOK_EXIT"

echo "project-minimum invalid value: rigor-minimum: extreme → invalid-value finding, exit 0"
project=$(make_project)
printf 'rigor-minimum: extreme\n' > "$project/.bionic/config.yaml"
run_write "$project/.bionic/docs/plans/epic-01-demo/proj-invalid.plan.md" "$(build_plan intent=build rigor=double)"
assert_eq "floor_project_invalid_value_logs exit 0" 0 "$HOOK_EXIT"
assert_contains "floor_project_invalid stderr names project-minimum" "project-minimum" "$HOOK_STDERR"
assert_contains "floor_project_invalid audit says invalid" "invalid rigor-minimum" "$(read_audit "$project")"

echo "epic-minimum: epic.plan.md rigor-minimum double + plan rigor single → log epic-minimum"
project=$(make_project)
cat > "$project/.bionic/docs/plans/epic-01-demo/epic.plan.md" <<'EOF'
---
governing-skill: canonical-sdlc
canonical_sdlc_version: 14
rigor-minimum: "double"
---

# Epic
EOF
run_write "$project/.bionic/docs/plans/epic-01-demo/epic-minimum.plan.md" "$(build_plan intent=build rigor=single)"
assert_eq "floor_epic_violation_logs exit 0" 0 "$HOOK_EXIT"
assert_contains "floor_epic stderr names epic-minimum" "epic-minimum" "$HOOK_STDERR"
assert_contains "floor_epic audit names the quoted level" "epic minimum double" "$(read_audit "$project")"

echo "epic-minimum: epic names a plan that doesn't exist → silent (fail-open)"
project=$(make_project)
run_write "$project/.bionic/docs/plans/epic-01-demo/epic-missing.plan.md" "$(build_plan intent=build rigor=single)"
assert_eq "floor_epic_plan_missing_silent exit 0" 0 "$HOOK_EXIT"

echo "audit file + parent dir created on first finding"
project=$(make_project)
run_write "$project/.bionic/docs/plans/epic-01-demo/audit-create.plan.md" "$(build_plan intent=spike rigor=double)"
assert_eq "floor_audit_file_created exit 0" 0 "$HOOK_EXIT"
if [ -f "$(audit_file_for "$project")" ]; then
  ok "floor_audit_file_created (file + dir created)"
else
  no "floor_audit_file_created (file missing)"
fi

echo "all-violations fixture (intent + project + epic floors) → still exit 0, all three logged"
project=$(make_project)
printf 'rigor-minimum: double\n' > "$project/.bionic/config.yaml"
cat > "$project/.bionic/docs/plans/epic-01-demo/epic.plan.md" <<'EOF'
---
governing-skill: canonical-sdlc
canonical_sdlc_version: 14
rigor-minimum: double
---

# Epic
EOF
run_write "$project/.bionic/docs/plans/epic-01-demo/all-violations.plan.md" "$(build_plan intent=incident-response rigor=single)"
assert_eq "floor_never_blocks exit 0" 0 "$HOOK_EXIT"
assert_contains "floor_never_blocks logs intent-minimum" "intent-minimum" "$(read_audit "$project")"
assert_contains "floor_never_blocks logs project-minimum" "project-minimum" "$(read_audit "$project")"
assert_contains "floor_never_blocks logs epic-minimum" "epic-minimum" "$(read_audit "$project")"

# Only the key `rigor-override:` is detected; with it a floor finding logs "user-overridden", and the write succeeds
# either way.

echo
section "rigor-override: marker (epic-14 AC-10, AC-11)"

RIGOR_OVERRIDE_LINE='rigor-override: by chris on 2026-08-01'

echo "project-minimum violated + rigor-override marker → writes cleanly, logs user-overridden, not the violation"
project=$(make_project)
printf 'rigor-minimum: double\n' > "$project/.bionic/config.yaml"
# The marker stands beside the override event that wrote it, as the plan's shape asks of every override line.
RO_PLAN="$project/.bionic/docs/plans/epic-01-demo/override-present.plan.md"; : > "$RO_PLAN"; RO_LOG="$(run_log "$RO_PLAN")"
mkdir -p "${RO_LOG%/*}"; printf 'run/v1|ev=override|setting=rigor|value=single|by=chris|at=2026-08-01T00:00:00Z\n' > "$RO_LOG"
run_write "$RO_PLAN" \
  "$(build_plan intent=build rigor=single override="$RIGOR_OVERRIDE_LINE")"
assert_eq "rigor_override_present exit 0" 0 "$HOOK_EXIT"
assert_contains "rigor_override_present stderr says user-overridden" "user-overridden" "$HOOK_STDERR"
assert_contains "rigor_override_present audit says user-overridden" "user-overridden" "$(read_audit "$project")"
expect_absent "rigor_override_present stderr does not name the violation text" "project minimum" "$HOOK_STDERR"
expect_absent "rigor_override_present audit does not name the violation text" "project minimum" "$(read_audit "$project")"

echo "project-minimum violated, NO marker → existing violation log unchanged"
project2=$(make_project)
printf 'rigor-minimum: double\n' > "$project2/.bionic/config.yaml"
run_write "$project2/.bionic/docs/plans/epic-01-demo/override-absent.plan.md" \
  "$(build_plan intent=build rigor=single)"
assert_eq "rigor_override_absent exit 0" 0 "$HOOK_EXIT"
expect_absent "rigor_override_absent audit does not say user-overridden" "user-overridden" "$(read_audit "$project2")"

# resolve_project_root computes the root from `git rev-parse --git-common-dir` and never walks up for a `.bionic/`;
# the repos and the worktree are real, since the behaviour under test is git's own.
echo
section "AC-10: computed root resolution"


# main has .bionic/; wt, its worktree, has its own on purpose; nb has never had one; out is no repository.
ac10_tmp=$(cd "$(mktemp -d)" && pwd -P); cleanup_dirs+=("$ac10_tmp")
ac10_main="$ac10_tmp/main"
mkdir -p "$ac10_main/.bionic/docs/plans/epic-01-demo" "$ac10_main/deep/sub/dir"
git -C "$ac10_main" init -q .
git -C "$ac10_main" commit -q --allow-empty -m init
git -C "$ac10_main" worktree add -q "$ac10_tmp/wt" -b ac10-wt
ac10_wt="$ac10_tmp/wt"
mkdir -p "$ac10_wt/.bionic/docs/plans/epic-01-demo"
ac10_nb="$ac10_tmp/nobionic"; mkdir -p "$ac10_nb"; git -C "$ac10_nb" init -q .
ac10_out="$ac10_tmp/outside"; mkdir -p "$ac10_out"
engage "$ac10_main"
engage "$ac10_nb"






# git before 2.31 rejects `--path-format` with exit 129; the shim rejects only that flag and `exec`s the real git.
# [WALL: hooks/canonical-sdlc-governing-skill.sh]
ac10_oldgit=$(mktemp -d); cleanup_dirs+=("$ac10_oldgit")
ac10_real_git=$(command -v git)
{
  printf '#!/bin/bash\n'
  printf 'for a in "$@"; do\n'
  printf '  [ "$a" = "--path-format=absolute" ] && exit 129\n'
  printf 'done\n'
  printf 'exec %s "$@"\n' "$ac10_real_git"
} > "$ac10_oldgit/git"
chmod +x "$ac10_oldgit/git"





echo "e2e: unframed artifact in a repo where .bionic/ never existed → block"
run_write "$ac10_nb/.bionic/docs/plans/epic-01-demo/never-existed.plan.md" "$MISSING_FM"

echo "e2e: floor-violating plan under a worktree-local .bionic/ → blocks as misplaced, naming main's tree"
run_write "$ac10_wt/.bionic/docs/plans/epic-01-demo/wt-floor.plan.md" "$(build_plan intent=spike rigor=double)"
assert_eq "ac10_e2e_worktree exit 2 (misplaced)" 2 "$HOOK_EXIT"
assert_contains "ac10_e2e_worktree names the parent repo's docs root" \
  "$ac10_main/.bionic/docs/plans/" "$HOOK_VSTDERR"
run_write "$ac10_main/.bionic/docs/plans/epic-01-demo/main-floor.plan.md" "$(build_plan intent=spike rigor=double)"
assert_eq "ac10_e2e_worktree_pair exit 0" 0 "$HOOK_EXIT"
assert_contains "ac10_e2e_worktree_pair finding keyed on the main repo" "spike-cap" "$(read_audit "$ac10_main")"

echo "e2e: git < 2.31 → a correctly-placed artifact is still correctly placed"
run_write_oldgit() {  # like run_write, with the old-git shim first on PATH and cwd elsewhere
  local file_path="$1" content="$2" input tmp_err
  input=$(jq -n --arg p "$file_path" --arg c "$content" --arg s "$GS_SID" \
    '{session_id: $s, tool_name: "Write", tool_input: {file_path: $p, content: $c}}')
  tmp_err=$(mktemp)
  if (cd "$ac10_out" && HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" PATH="$ac10_oldgit:$PATH" bash "$HOOK" <<< "$input") \
       >/dev/null 2>"$tmp_err"; then
    HOOK_EXIT=0
  else
    HOOK_EXIT=$?
  fi
  HOOK_STDERR=$(cat "$tmp_err")
  # Guarded and `|| true`: the suite runs under `set -e` and the hook exits 2 on a refusal.
  HOOK_VSTDERR=""
  if [ "$HOOK_EXIT" -ne 0 ]; then
    HOOK_VSTDERR=$( (cd "$ac10_out" && HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" \
      PATH="$ac10_oldgit:$PATH" BIONIC_WALL_VERBOSE=1 bash "$HOOK" <<< "$input") 2>&1 >/dev/null) || true
  fi
  rm -f "$tmp_err"
}
ac10_og="$ac10_tmp/oldgit"; mkdir -p "$ac10_og"; git -C "$ac10_og" init -q .
engage "$ac10_og"
run_write_oldgit "$ac10_og/.bionic/docs/plans/epic-01-demo/oldgit.plan.md" "$(build_plan)"
assert_eq "ac10_e2e_oldgit valid artifact allowed" 0 "$HOOK_EXIT"
run_write_oldgit "$ac10_og/notes/rogue.plan.md" "$(build_plan)"
assert_eq "ac10_e2e_oldgit misplaced artifact blocked" 2 "$HOOK_EXIT"
assert_contains "ac10_e2e_oldgit names the artifact's own repo, not the session cwd" \
  "$ac10_og/.bionic/docs/plans/" "$HOOK_VSTDERR"


section "THEMES: at wave and epic scale a requirements write holds its REQs under three to six theme sections, each opening on one sentence"
# fails-when: the flat list writes, or a themed one is refused.
# th_req <scale> <body> -> a requirements artifact: the shared frontmatter and Goal, then <body>.
th_req() { printf '%s\n%s' "$(build_plan version=14 scale="$1" step=1 skill=agent-skills:idea-refine)" "$2"; }
# th_theme <heading> <first body line> <REQ id...> -> one `## ` section holding those REQs.
th_theme() {
  local h="$1" first="$2" r; shift 2
  printf '\n## %s\n\n%s\n' "$h" "$first"
  for r in "$@"; do printf '\n### REQ-%s — requirement %s\n\nprovenance: fixture\n\n- AC-%s.1 It holds. Fails when: it does not.\n' "$r" "$r" "$r"; done
}
TH_P=$(make_project)
TH_F="$TH_P/.bionic/docs/specs/epic-01-demo/wave-01-x.requirements.md"
TH_THREE="$(th_theme 'The run closes itself' 'The run reaches its card without a person.' 1 2)$(th_theme 'Rules tested where they run' 'Every rule the door runs is tested through the door.' 3)$(th_theme 'The pages' 'The pages say what the run knows.' 4 5)"
run_write "$TH_F" "$(th_req wave "$TH_THREE")"
assert_eq "THEMES-1 three themed sections, each opening on a sentence, are written" 0 "$HOOK_EXIT"
run_write "$TH_F" "$(th_req wave "$(th_theme 'Requirements' 'Everything the wave ships.' 1 2 3 4 5)")"
assert_eq "THEMES-2 the flat list under ## Requirements is refused" 2 "$HOOK_EXIT"
assert_contains "THEMES-2b …naming the first REQ under it" "REQ-1 is under '## Requirements'" "$HOOK_STDERR"
assert_contains "THEMES-2c …and the rule" "theme rule" "$HOOK_STDERR"
run_write "$TH_F" "$(th_req wave "$(th_theme 'The run closes itself' 'The run reaches its card.' 1 2)$(th_theme 'The pages' 'The pages say it.' 3)")"
assert_eq "THEMES-3 two theme sections are refused" 2 "$HOOK_EXIT"
assert_contains "THEMES-3b …naming the count and the rule" "2 theme sections, not 3 to 6 (theme rule" "$HOOK_STDERR"
TH_SEVEN=""; for th_i in 1 2 3 4 5 6 7; do TH_SEVEN="$TH_SEVEN$(th_theme "Theme $th_i" "The wave does thing $th_i." "$th_i")"; done
run_write "$TH_F" "$(th_req epic "$TH_SEVEN")"
assert_eq "THEMES-4 seven theme sections at epic scale are refused" 2 "$HOOK_EXIT"
assert_contains "THEMES-4b …naming the count" "7 theme sections, not 3 to 6" "$HOOK_STDERR"
run_write "$TH_F" "$(th_req wave "$(th_theme 'The run closes itself' 'provenance: charter theme 1' 1 2)$(th_theme 'Rules tested where they run' 'Every rule is tested through the door.' 3)$(th_theme 'The pages' 'The pages say it.' 4)")"
assert_eq "THEMES-5 a theme whose first body line is a provenance: line is refused" 2 "$HOOK_EXIT"
assert_contains "THEMES-5b …naming the theme's heading" "'The run closes itself' opens on no sentence" "$HOOK_STDERR"
run_write "$TH_F" "$(th_req wave "$(th_theme 'The run closes itself' '- a list item, not a sentence.' 1 2)$(th_theme 'Rules tested where they run' 'Every rule is tested through the door.' 3)$(th_theme 'The pages' 'The pages say it.' 4)")"
assert_eq "THEMES-6 a theme whose first body line is a list item is refused" 2 "$HOOK_EXIT"
assert_contains "THEMES-6b …naming the theme's heading" "'The run closes itself' opens on no sentence" "$HOOK_STDERR"
run_write "$TH_F" "$(th_req task "$(th_theme 'Requirements' 'Everything the task ships.' 1 2 3 4 5)")"
assert_eq "THEMES-7 at task scale the flat list is written" 0 "$HOOK_EXIT"

# The tree is created on the first canonical-sdlc artifact write, never at session start; the fixture is a bare repo,
# since a pre-created .bionic/docs/ would hide the defect.
echo
g15() { run_write "$project/.bionic/docs/plans/epic-01-demo/wave-01-x.plan.md" "$(build_plan version=15 step=4)$(printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n| T1 | 4 | build | One. | — | 30 | R | a.sh | — |\n%s\n' "$1")"
  printf '%s|%s' "$HOOK_EXIT" "$(printf '%s\n' "$HOOK_VSTDERR" | /usr/bin/grep -o "T[12]: [a-z]* [a-z]*" | head -1)"; }
assert_eq "V15-ROW-1 a second row of one id is refused at the write, the row named" "2|T1: duplicate id" "$(g15 '| T1 | 4 | build | Two. | — | 30 | R | b.sh | — |')"
assert_eq "V15-ROW-2 a row of a kind outside the vocabulary is refused, the row named" "2|T2: kind bogus" "$(g15 '| T2 | 4 | bogus | Two. | — | 30 | R | b.sh | — |')"
assert_eq "V15-ROW-3 the same table whose second row has its own id and a known kind is admitted" "0|" "$(g15 '| T2 | 4 | build | Two. | — | 30 | R | b.sh | — |')"
assert_eq "V15-ROW-4 a row of the kind walk, its record its artifact, is admitted" "0|" "$(g15 '| T2 | 5 | walk | The walk. | T1 | 30 | R | record/walk.md | record/walk.md |')"
WG="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/write-gate.sh"
wg() { bash -c '. "$1"; shift; write_gate_say "$@" || exit $?; printf "%s|%s|%s" "$WG_FACT" "$WG_FIX" "$WG_DETAIL"' _ "$WG" "$@"; }
assert_eq "WG-1 a key says its fact, fix and detail" "this artifact declares no governing skill|add a 'governing-skill:' line|canonical-sdlc artifact 'x.plan.md' is missing a 'governing-skill:' frontmatter field.
Path: /p/x.plan.md
Fix: add a non-empty 'governing-skill: <skill-id>' line to the frontmatter block." "$(wg no-governing x.plan.md /p/x.plan.md)"
assert_contains "WG-2 a frame key renders the path under the artifact" "invalid scale: 'huge' — allowed: task|wave|epic
Path: /p/x.plan.md" "$(wg bad-scale x.plan.md /p/x.plan.md huge)"
wh() { bash -c '. "$1"; . "$2"; shift 2; write_gate_header_fault "$@"; echo "rc=$? ${WG_FAULT[*]}"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/run.sh" "$WG" "$@"; }
assert_eq "WG-4 the header's first fault is named; a whole header has none" "rc=0 bad-scale huge|rc=0 mode|rc=1 " \
  "$(wh '' build double huge '' 0 '')|$(wh x build double wave '' 0 '')|$(wh '' build double wave '' 0 '')"
assert_eq "WG-6 the regression: and architecture: values are read in their places" "rc=0 bad-regression ned|rc=0 bad-owed architecture nah|rc=1 " \
  "$(wh '' build double wave '' 0 '' ned)|$(wh '' build double wave '' 0 '' '' nah)|$(wh '' build double wave '' 0 '' end required)"
assert_eq "WG-3 a key that is none of these says nothing, rc 2" "2 " "$(wg nope x /p >/dev/null; echo "$?") $(wg nope x /p 2>/dev/null)"
WRC=0; WR="$(bash -c '. "$1"; . "$2"; write_gate_refuse zz-rule x.plan.md /p/x.plan.md "T1: its line"' _ "$WG" "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/refuse.sh" 2>&1)" || WRC=$?
assert_eq "WG-5 a rule with no words of its own is refused, naming the rule and its line" "2|1|1" "$WRC|$(grep -c "rule 'zz-rule'" <<< "$WR")|$(grep -c 'T1: its line' <<< "$WR")"
# Each message is asked with a list carrying a word no copy holds, so a message that spells its own list is red.
WL="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
wl() { bash -c '. "$1"; WRITE_GATE_INTENTS="$WRITE_GATE_INTENTS zz-intent"; WRITE_GATE_SCALES="$WRITE_GATE_SCALES zz-scale"; WRITE_GATE_RIGORS="$WRITE_GATE_RIGORS zz-rigor"; shift; write_gate_say "$@"; printf "%s" "$WG_DETAIL"' _ "$WG" "$@"; }
assert_contains "TRIPLE-1 no-frontmatter names the three lists as they stand" "intent: <build|bugfix|refactor|tune|spike|incident-response|zz-intent>
  rigor: <single|double|zz-rigor>
  scale: <task|wave|epic|zz-scale>" "$(wl no-frontmatter x.plan.md /p/x.plan.md 15)"
assert_contains "TRIPLE-2 a missing intent names the intent list" "requires intent: (build|bugfix|refactor|tune|spike|incident-response|zz-intent)" "$(wl no-intent x.plan.md /p/x.plan.md)"
assert_contains "TRIPLE-3 a bad intent names the intent list" "invalid intent: 'q' — allowed: build|bugfix|refactor|tune|spike|incident-response|zz-intent" "$(wl bad-intent x.plan.md /p/x.plan.md q)"
assert_contains "TRIPLE-4 a missing and a bad scale name the scale list" "requires scale: (task|wave|epic|zz-scale)|invalid scale: 'q' — allowed: task|wave|epic|zz-scale" \
  "$(wl no-scale x.plan.md /p/x.plan.md | /usr/bin/grep -o 'requires scale: .*')|$(wl bad-scale x.plan.md /p/x.plan.md q | /usr/bin/grep -o "invalid scale: .*")"
assert_contains "TRIPLE-5 a bad rigor names the rigor list in words" "invalid rigor: 'q' — allowed: single, double or zz-rigor" "$(wl bad-rigor x.plan.md /p/x.plan.md q '')"
assert_eq "TRIPLE-6 the scale library's rows are the write gate's scales, and its refusal names them" "task wave epic|scale.sh: 'q' is no scale — use task, wave or epic" \
  "$(bash -c '. "$1"; printf "%s|" "$SCALE_ROWS"; scale_cell q patrol 2>&1' _ "$WL/scale.sh")"
assert_eq "TRIPLE-7 the intent list is spelt on one line of the two files, the scale list on one, the rigor words on none" "1 1 0" \
  "$(/usr/bin/grep -c 'incident-response' "$WL/write-gate.sh" | tr -d ' ') $(/usr/bin/grep -c 'WRITE_GATE_SCALES=' "$WL/write-gate.sh" | tr -d ' ') $(cat "$WL/scale.sh" | /usr/bin/grep -c 'single or double\|single|double\|task, wave or epic\|task|wave|epic' | tr -d ' ')"

section "WINDOW: a plan write the hook admitted leaves the run's log one file in the home, a line appended in its window too"
# Each tool call as the CLI makes it: the before-arm, the tool's bytes on disk, the after-arm.
. "$(dirname "$0")/lib/plan-fixture.sh"
WN_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"; WN_SB=$(cd "$(mktemp -d)" && pwd -P); cleanup_dirs+=("$WN_SB"); WN_N=0
WN_OWED="bionic: commit refused — a fact this step owes is missing (record each fact named)"
wn_world() {  # a fresh world: a run at step 5 bound to the session, its plan WN_P, its log WN_L in the home, its address WN_A
  WN_N=$((WN_N + 1)); WN_G="$WN_SB/g$WN_N"; mkdir -p "$WN_G/.bionic/tmp"; git -C "$WN_G" init -q
  git -C "$WN_G" commit -q --allow-empty -m seed; git -C "$WN_G" checkout -q -b wave/01-fixture
  WN_P="$(plan_fixture --current 5 "$WN_G/.bionic/docs/plans/epic-x/wave-x.plan.md" wave)"; WN_L="$(plan_fixture_log "$WN_P")"; WN_A="$WN_G/.bionic/docs/record/wave-x/run.log"
  : > "$WN_G/.bionic/tmp/engaged-$GS_SID.state"; bound_marker "$WN_G" "$GS_SID" "$WN_P"
}
wn_arm() {  # <PreToolUse|PostToolUse> <Write|Edit> <tool_input json> -> WN_RC
  WN_RC=0; jq -n --arg s "$GS_SID" --arg c "$WN_G" --arg e "$1" --arg t "$2" --argjson i "$3" '{session_id:$s, cwd:$c,
    hook_event_name:$e, tool_name:$t, tool_input:$i} + (if $e == "PostToolUse" then {tool_response:{type:"update"}} else {} end)' \
    | HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" bash "$HOOK" >/dev/null 2>&1 || WN_RC=$?
}
wn_edit_in() { jq -n --arg p "$WN_P" --arg o "$1" --arg n "$2" '{file_path:$p, old_string:$o, new_string:$n, replace_all:false}'; }
wn_made_edit() {  # <old> <new>: the Edit tool's bytes; the new string unquoted, as bash 3.2 keeps a quoted one's quotes
  local b n="$2"; b="$(cat "$WN_P"; printf x)"; b="${b%x}"; printf '%s' "${b/"$1"/$n}" > "$WN_P"
}
wn_append() { ( RUN_LOG="$WN_L"; . "$WN_LIB/log.sh"; log_append run "log=.bionic/tmp/runs/x-$WN_N.log" ) >/dev/null 2>&1 || :; }
wn_gate() {  # -> WN_GLINE: a commit's gate, its first line
  jq -n --arg s "$GS_SID" --arg c "$WN_G" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Bash",
    tool_input:{command:"git commit -m x"}}' | HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" CLAUDE_PROJECT_DIR= \
    BIONIC_PLUGINS_DIR="$WN_SB/np" bash "${BIONIC_HOOKS_DIR}/bash-walls.sh" >/dev/null 2>"$WN_SB/gate.err" || :
  WN_GLINE="$(head -1 "$WN_SB/gate.err")"
}
wn_one() { [ -f "$WN_L" ] && [ ! -e "$WN_A" ] && echo one; }  # the run's log stands in the home, no file at its address
wn_edit() {  # <old> <new> <append|none> [hand] — one admitted Edit, whole, an append or a hand log line in its window
  local in; in="$(wn_edit_in "$1" "$2")"; wn_arm PreToolUse Edit "$in"; WN_PRE="$WN_RC"; wn_made_edit "$1" "$2"
  [ -z "${4:-}" ] || printf 'run/v1|ev=hand|what=note|why=a hand line|at=2026-10-04T00:00:00Z\n' >> "$WN_A"
  [ "$3" != append ] || wn_append; wn_arm PostToolUse Edit "$in"
}
wn_world; wn_gate
assert_eq "WN-0 the world is honest before any tool call: its log one file in the home" "$WN_OWED|one" "$WN_GLINE|$(wn_one)"
wn_edit "fixture plan" "fixture plan, a ruling added" append
expect_nonempty "WN-1 the log took the window's line" "$(/usr/bin/grep -F "log=.bionic/tmp/runs/x-$WN_N.log" "$WN_L")"
wn_gate
assert_eq "WN-1 an admitted Edit with an append in its window leaves the log one file in the home, its commit refused only for the fact owed" \
  "0|one|$WN_OWED" "$WN_PRE|$(wn_one)|$WN_GLINE"
wn_world; wn_edit "fixture plan" "fixture plan, a ruling added" append; wn_edit "a ruling added" "a ruling added at 9:36" append
WN_BODY="$(cat "$WN_P"; printf x)"; WN_BODY="${WN_BODY%x}| a line the orchestrator wrote |
"
WN_IN="$(jq -n --arg p "$WN_P" --arg c "$WN_BODY" '{file_path:$p, content:$c}')"
wn_arm PreToolUse Write "$WN_IN"; WN_PRE="$WN_RC"; printf '%s' "$WN_BODY" > "$WN_P"; wn_append; wn_arm PostToolUse Write "$WN_IN"; wn_gate
assert_eq "WN-3 two Edits back to back and a Write, each with an append in its window, leave the log one file in the home; the commit is not refused for them" \
  "0|one|$WN_OWED" "$WN_PRE|$(wn_one)|$WN_GLINE"
wn_world; wn_edit "fixture plan" "fixture plan, a ruling added" append hand; wn_gate
assert_eq "WN-4 a hand line at the log's address beside the admitted Edit's window is read by no reader: the home's log lacks it and the commit judges as before" \
  "0|0|1|$WN_OWED" "$WN_PRE|$(/usr/bin/grep -c 'why=a hand line|' "$WN_L")|$(/usr/bin/grep -c 'why=a hand line|' "$WN_A" 2>/dev/null)|$WN_GLINE"

section "5b — the artifact wall is armed by the PROJECT, not by the run"
# The artifact that CREATES a run is written while no run is open, so the wall is armed by the project instead: a
# `.bionic/` tree at the root, a target path inside one, or content declaring `canonical_sdlc_version`.
AB_SB=$(cd "$(mktemp -d)" && pwd -P); cleanup_dirs+=("$AB_SB"); mkdir -p "$AB_SB/home" "$AB_SB/plugins"
ab_write() {  # <cwd> <file_path> <content> -> AB_ST / AB_OUT / AB_ERR
  local in; in=$(jq -n --arg s "$GS_SID" --arg c "$1" --arg p "$2" --arg t "$3" \
    '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Write",tool_input:{file_path:$p,content:$t}}')
  AB_ST=0; AB_OUT=$(printf '%s' "$in" | env HOME="$AB_SB/home" BIONIC_PLUGINS_DIR="$AB_SB/plugins" CLAUDE_CODE_SESSION_ID="$GS_SID" \
    bash "$HOOK" 2>"$AB_SB/.err") || AB_ST=$?
  AB_ERR=$(cat "$AB_SB/.err")
}
AB_UNRELATED="$AB_SB/gs-unrelated"; mkdir -p "$AB_UNRELATED/docs/plans"; engage "$AB_UNRELATED"
ab_write "$AB_UNRELATED" "$AB_UNRELATED/docs/plans/deploy.plan.md" $'# deploy steps\n'
expect_eq "a .plan.md claiming nothing, in a project with no .bionic -> exit 0" "0" "$AB_ST"
expect_empty "…and nothing on stdout" "$AB_OUT"
expect_empty "…and nothing on stderr" "$AB_ERR"
ab_write "$AB_UNRELATED" "$AB_UNRELATED/docs/plans/deploy.plan.md" $'---\ncanonical_sdlc_version: 14\n---\n\n# deploy\n'
expect_eq "…but the same write DECLARING canonical_sdlc_version is refused as misplaced" "2" "$AB_ST"
AB_FIRST="$AB_SB/gs-first"; mkdir -p "$AB_FIRST"; engage "$AB_FIRST"
ab_write "$AB_FIRST" "$AB_FIRST/.bionic/docs/plans/epic-01/wave-01.plan.md" $'# a plan with no frontmatter at all\n'
expect_eq "a project's FIRST artifact, written into .bionic before any run exists, is gated" "2" "$AB_ST"

section "RECORD-AMENDED: a record on disk is amended at its older version, and where git tracks it; a new or lowered one is refused"
RA_P=$(make_project); RA_H="$RA_P/.bionic/docs/adrs/epic-01-demo"; RA_T="$RA_P/docs/adrs"; mkdir -p "$RA_T"
RA_S="$RA_P/.bionic/docs/specs/epic-01-demo/a.spec.md"
for ra in "$RA_H/adr-1.md 13" "$RA_H/adr-2.md 14" "$RA_S 12" "$RA_T/adr-3.md 14" "$RA_T/adr-4.md 13" "$RA_T/adr-5.md 14"; do
  build_plan version="${ra##* }" > "${ra% *}"
done
git -C "$RA_P" add docs/adrs/adr-3.md docs/adrs/adr-4.md
ra_w() { run_write "$1" "$(build_plan version="$2")"; RA="$RA$HOOK_EXIT"; }
ra_e() { run_edit "$1" "$2" "$3"; RA="$RA$HOOK_EXIT"; }

RA=""; ra_e "$RA_H/adr-1.md" "Plan body" New; ra_w "$RA_H/adr-1.md" 13; ra_e "$RA_S" "Plan body" New
assert_eq "RA-1 a record at 13 and a spec at 12, on disk, are amended" 000 "$RA"
RA=""; ra_w "$RA_H/adr-9.md" 13; ra_w "$RA_H/adr-1.md" 12; ra_e "$RA_H/adr-2.md" "version: 14" "version: 13"
assert_eq "RA-2 a new one at 13, and one lowered, are refused" 222 "$RA"
RA=""; ra_e "$RA_T/adr-3.md" "Plan body" New; ra_w "$RA_T/adr-3.md" 14; ra_e "$RA_T/adr-4.md" "Plan body" New
assert_eq "RA-3 a record git tracks outside the docs root is amended, at 14 and at 13" 000 "$RA"
RA=""; ra_e "$RA_T/adr-5.md" "Plan body" New; ra_w "$RA_T/adr-9.md" 13; ra_w "$RA_T/adr-*.md" 14
assert_eq "RA-4 one git does not track is refused there, a name that globs to a tracked one too" 222 "$RA"
RA=""; ra_e "$RA_T/adr-3.md" "version: 14" "version: 13"
assert_contains "RA-5 a tracked one lowered is refused for its version" "2|bionic: write refused — this artifact declares an unsupported" "$RA|$HOOK_STDERR"

section "CONFIG-HOME: a finding is written under the config home the session names, and nothing of it under HOME"
# fails-when: payload/scripts/lib/root.sh audit_path builds its folder from $HOME/.claude instead of asking claude_home,
# so a named config home still gets nothing and HOME gets the finding (CH-1, CH-2); a session naming none writes
# anywhere but $HOME/.claude (CH-3).
CH_SB=$(cd "$(mktemp -d)" && pwd -P); cleanup_dirs+=("$CH_SB")
ch_write() {  # <label> [VAR=value]... -> CH_P, a project with a floor finding written under HOME=CH_SB/<label>/home
  local label="$1" in; shift
  CH_P=$(make_project); mkdir -p "$CH_SB/$label/home"
  in=$(jq -n --arg p "$CH_P/.bionic/docs/plans/epic-01-demo/ch.plan.md" --arg s "$GS_SID" \
    --arg c "$(build_plan intent=incident-response rigor=single)" \
    '{session_id:$s,tool_name:"Write",tool_input:{file_path:$p,content:$c}}')
  CH_RC=0
  env HOME="$CH_SB/$label/home" CLAUDE_CODE_SESSION_ID="$GS_SID" "$@" bash "$HOOK" <<< "$in" >/dev/null 2>&1 || CH_RC=$?
}
ch_audit() { local f; f="$1/logs/$(slug_for "$CH_P")/sdlc-audit.md"; if [ -f "$f" ]; then cat "$f"; fi; }
ch_folders() { find "$1" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' '; }

ch_write cfg CLAUDE_CONFIG_DIR="$CH_SB/cfg/config"
assert_eq "CH-1 a floor finding with CLAUDE_CONFIG_DIR named exits 0" 0 "$CH_RC"
assert_contains "CH-1 …its audit line is under the named config home" "intent-minimum" "$(ch_audit "$CH_SB/cfg/config")"
assert_eq "CH-1 …one folder under its logs" 1 "$(ch_folders "$CH_SB/cfg/config/logs")"
assert_eq "CH-1 …and none under HOME's" 0 "$(ch_folders "$CH_SB/cfg/home/.claude/logs")"

ch_write both BIONIC_CLAUDE_HOME="$CH_SB/both/bionic" CLAUDE_CONFIG_DIR="$CH_SB/both/config"
assert_contains "CH-2 with both named, the audit line is under BIONIC_CLAUDE_HOME, which outranks the other" \
  "intent-minimum" "$(ch_audit "$CH_SB/both/bionic")"
assert_eq "CH-2 …and no folder under CLAUDE_CONFIG_DIR's logs" 0 "$(ch_folders "$CH_SB/both/config/logs")"
assert_eq "CH-2 …nor under HOME's" 0 "$(ch_folders "$CH_SB/both/home/.claude/logs")"

ch_write none
assert_contains "CH-3 with none named, the audit line is under \$HOME/.claude, as before" \
  "intent-minimum" "$(ch_audit "$CH_SB/none/home/.claude")"
assert_eq "CH-3 …one folder under HOME's logs" 1 "$(ch_folders "$CH_SB/none/home/.claude/logs")"

# A shell that refuses unset variables, run with no home folder set: the one quiet answer is rc 1 and nothing printed.
ch_audit_path() {  # <env arg>... -> "<rc> <stdout> <stderr>" of audit_path /p/proj in a `set -u` shell
  local out err rc=0
  err=$(mktemp "$CH_SB/err.XXXXXX")
  out=$(env -u HOME -u BIONIC_CLAUDE_HOME -u CLAUDE_CONFIG_DIR "$@" bash -c 'set -u; . "$1/payload/scripts/lib/root.sh"; audit_path /p/proj' \
    _ "$BIONIC_SCRIPTS_DIR" 2>"$err") || rc=$?
  printf '%s|%s|%s' "$rc" "$out" "$(cat "$err")"
}
CH_NOHOME="$(ch_audit_path)"
assert_eq "CH-4 with no home folder set, audit_path answers rc 1 with nothing on stdout or stderr" "1||" "$CH_NOHOME"
CH_CFG="$(ch_audit_path CLAUDE_CONFIG_DIR=/cfg)"
assert_eq "CH-4 …while a named config home still answers without HOME" "0|/cfg/logs/proj-$(printf '%s' /p/proj | cksum | cut -d' ' -f1)/sdlc-audit.md|" "$CH_CFG"

section "NO-LAYOUT-LIMITS: a requirement, a decision and a task titled in forty characters, with a backtick in a first sentence, are admitted at the write, the put and the approval"
# fails-when: a limit only a drawn card needed is kept: the title cap at the plan's write, or the Approach cell's
# backtick, width or one-per-requirement rule at the put or the approval of the design.
declare -F plan_fixture >/dev/null 2>&1 || . "$(dirname "$0")/lib/plan-fixture.sh"
NL_T='The title of forty characters, written x'
NL_ROW="| T1 | 4 | build | ${NL_T}. It reads \`a.sh\` whole. | — | 30 | R | a.sh | — |"
nl_write() {  # <tenth heading cell or ""> <row>
  run_write "$project/.bionic/docs/plans/epic-01-demo/wave-01-x.plan.md" "$(build_plan version=15 step=4)$(printf '\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |%s\n|---|---|---|---|---|---|---|---|---|\n%s\n' "${1:+ $1 |}" "$2")"; printf '%s' "$HOOK_EXIT"; }
assert_eq "NL-0 precondition: the title is forty characters" 40 "${#NL_T}"
assert_eq "NL-1 a plan whose Tasks cell opens on that title, a backtick in its sentence, is admitted at the write" 0 "$(nl_write '' "$NL_ROW")"
assert_eq "NL-1b …and the same row under a tenth heading cell is refused there, so the write judged the table" 2 "$(nl_write status "$NL_ROW pending |")"
NL_G="$(cd "$(mktemp -d)" && pwd -P)"; cleanup_dirs+=("$NL_G"); mkdir -p "$NL_G/tests"
git -C "$NL_G" init -q && git -C "$NL_G" checkout -q -b wave/01-fixture
printf '#!/bin/bash\nsection "§ONE: the one section"\n' > "$NL_G/tests/a.test.sh"; git -C "$NL_G" add tests && git -C "$NL_G" commit -qm tests
NL_P="$(plan_fixture --current 1 "$NL_G/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | ${NL_T}. It reads \`a.sh\` whole. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"
NL_L="$(plan_fixture_log "$NL_P")"; /usr/bin/grep -v 'ev=approval' "$NL_L" > "$NL_L.t" && mv "$NL_L.t" "$NL_L"; seal_fixture "$NL_P" "$NL_L"
bound_marker "$NL_G" "$GS_SID" "$NL_P"
NL_D="${NL_P%/plans/*}/specs/epic-99-fixture/wave-01-fixture"
printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' "- ${NL_T}: not this run." '' \
  '## Requirements and acceptance criteria' '' "### REQ-1 — ${NL_T}" '' 'It reads `a.sh` whole.' '' 'provenance: user 2026-10-13 "do it"' \
  '- AC-1.1 the criterion. Fails when: it does not hold.' > "$NL_D.requirements.md"
NL_A="the approach is ninety columns wide, and it reads \`a.sh\` whole, as the design says it does"
printf '%s\n' '# spec' '' '## Goal' '' 'A design.' '' '## Design' '' 'One design.' '' '### Component boundaries' '' \
  "- D1 — ${NL_T}. It reads \`a.sh\` whole. (D1; REQ-1)" '' '## Test design' '' '| Requirement | Approach | Criterion | Test type | Test | Fails when |' \
  '|---|---|---|---|---|---|' "| REQ-1 | ${NL_A} | AC-1.1 | static | \`tests/a.test.sh\` new § PIN | the pin is gone |" \
  '| REQ-1 | a second approach to the one requirement | AC-1.1 | unit | `tests/a.test.sh` § ONE | the section is gone |' > "$NL_D.spec.md"
assert_eq "NL-2 precondition: the Approach cell is ninety columns" 90 "$(bionic_cols "$NL_A")"
nl_poke() { ( cd "$NL_G" && HOME="$FAKE_HOME" CLAUDE_CODE_SESSION_ID="$GS_SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" ) > "$NL_G.out" 2>&1; echo "$?"; }
nl_n() { /usr/bin/grep -c "^run/v1|ev=approval|key=step$1|" "$NL_L" || :; }
for nl_s in 0 1 2 3; do
  bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$NL_P" "$nl_s"
  nl_v=step$nl_s; [ "$nl_s" != 3 ] || nl_v=plan
  NL_PUT="$(nl_poke put "$nl_v")"; NL_SAID="$(/usr/bin/grep -c "^document: " "$NL_G.out" || :)"; cp "$NL_G.out" "$NL_G.put"; NL_APP="$(nl_poke approve "$nl_v")"
  assert_eq "NL-3.$nl_s put $nl_v admits its document (exit 0), printing its facts, and approve records it (exit 0), once" \
    "0|1|0|1" "$NL_PUT|$NL_SAID|$NL_APP|$(nl_n "$nl_s")"
  [ "$NL_APP" = 0 ] || sed "s/^/    | /" "$NL_G.put" "$NL_G.out"
done

finish
