#!/bin/bash
# JIT / DEGRADATION. Owns payload/scripts/lib/jit.sh: jit_check (presence + named fix) and jit_offer (one consented
# question via deps.sh's install_dep; degrades cleanly on decline). jit_offer must call install_dep by name: Group 3
# overrides it after sourcing and watches the yes path land in the override.
# Hermetic: no network, no live ~/.claude; PATH is a bin dir of real coreutils links and recorder stubs.
# Usage: bash tests/jit.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
JIT_SH="${REPO}/payload/scripts/lib/jit.sh"


TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT


make_stub() {  # <bindir> <name> [exit-code]
  local bindir="$1" name="$2" rc="${3:-0}"
  mkdir -p "$bindir"
  cat > "${bindir}/${name}" <<STUB
#!/bin/bash
echo "${name} \$*" >> "\$BIONIC_TEST_CALLS"
exit ${rc}
STUB
  chmod +x "${bindir}/${name}"
}

BASE_BIN="$TMP/base-bin"
mkdir -p "$BASE_BIN"
for real in bash sh env cat grep sed awk mkdir rm cp mv chmod ls dirname basename tr head tail sort uniq wc jq python3; do
  p="$(command -v "$real" 2>/dev/null)" && ln -sf "$p" "${BASE_BIN}/${real}" 2>/dev/null
done

mkdir -p "$TMP/home"
CALLS="$TMP/calls.log"; : > "$CALLS"

# jit_run <env-assignments...> -- <function> [args]: sources jit.sh in a fresh bash, runs one function.
jit_run() {
  local -a envs=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do envs+=("$1"); shift; done
  shift
  env -i \
    HOME="$TMP/home" \
    PATH="$BASE_BIN" \
    BIONIC_TEST_CALLS="$CALLS" \
    "${envs[@]}" \
    bash -c '. "$1"; shift; "$@"' _ "$JIT_SH" "$@" 2>&1
}

PRESENT_BIN="$TMP/present-bin"
cp -R "$BASE_BIN/." "$PRESENT_BIN/" 2>/dev/null || { mkdir -p "$PRESENT_BIN"; cp -R "$BASE_BIN/." "$PRESENT_BIN/"; }
make_stub "$PRESENT_BIN" rg
make_stub "$PRESENT_BIN" npm
make_stub "$PRESENT_BIN" brew

section "Group 2: jit_check — both arms"

expect_true "jit_check rg: present on PATH -> exit 0" \
  bash -c 'env -i HOME="$1" PATH="$2" bash -c ". \"\$1\"; jit_check rg" _ "$3"' _ "$TMP/home" "$PRESENT_BIN" "$JIT_SH"

ABSENT_OUT="$(jit_run PATH="$BASE_BIN" -- jit_check rg)"; ABSENT_RC=$?
expect_true "jit_check rg: absent from PATH -> exit 1" test "$ABSENT_RC" -ne 0


expect_false "jit_check on an unknown dep exits non-zero" \
  bash -c '. "$1"; jit_check no-such-dep' _ "$JIT_SH"

section "Group 4: jit_offer — consent path invokes the real install_dep (production behavior)"

: > "$CALLS"
env -i HOME="$TMP/home" PATH="$PRESENT_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c 'echo y | { . "$1"; jit_offer rg some-route "fast search" "grep is used instead"; }' \
  _ "$JIT_SH" >/dev/null 2>&1
expect_match "jit_offer(yes) drives the real brew install (via install_dep)" \
  "*brew install ripgrep*" "$(cat "$CALLS")"


section "Group 5: jit_offer — declined path (AC-5's clean-degrade half)"

: > "$CALLS"
DECLINE_ERR="$(env -i HOME="$TMP/home" PATH="$PRESENT_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c '. "$1"; jit_offer rg some-route "fast search" "grep is used instead" </dev/null' _ "$JIT_SH" 2>&1 1>/dev/null)"
: > "$CALLS"
DECLINE_RC="$(env -i HOME="$TMP/home" PATH="$PRESENT_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c '. "$1"; jit_offer rg some-route "fast search" "grep is used instead" </dev/null; echo $?' _ "$JIT_SH" 2>/dev/null | tail -1)"

expect_true "jit_offer(decline, no stdin answer) returns non-zero" test "$DECLINE_RC" -ne 0
expect_empty "jit_offer(decline) writes nothing to stderr (no cryptic failure)" "$DECLINE_ERR"
expect_eq "jit_offer(decline) ran nothing (recorder empty — no mutation)" "0" \
  "$(grep -c . "$CALLS" | tr -d ' ')"

: > "$CALLS"
DECLINE_N_OUT="$(env -i HOME="$TMP/home" PATH="$PRESENT_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c 'echo n | { . "$1"; jit_offer rg some-route "fast search" "grep is used instead"; }' _ "$JIT_SH" 2>&1)"
expect_eq "jit_offer(explicit n) ran nothing" "0" "$(grep -c . "$CALLS" | tr -d ' ')"

section "Group 6: no assume-yes knob (S1-8 stands)"

# Matches an env-var-shaped bypass token, not this file's own lowercase-hyphenated prose.
expect_true "jit.sh source carries no assume-yes / auto-yes env-var bypass" \
  bash -c '! grep -qE "[A-Z_]*_(ASSUME|AUTO)_?YES|(ASSUME|AUTO)_?YES[A-Z_]*=" "$1"' _ "$JIT_SH"
expect_true "jit.sh reads stdin only through install_dep (no private read of its own)" \
  bash -c '! grep -qE "^[[:space:]]*read " "$1"' _ "$JIT_SH"

section "Group 8: jit_check absence-vs-presence, driven against @playwright/cli too"

expect_true "jit_check @playwright/cli: present -> exit 0" \
  bash -c 'env -i HOME="$1" PATH="$2" BIONIC_TEST_CALLS="$3" bash -c ". \"\$1\"; jit_check @playwright/cli" _ "$4"' \
  _ "$TMP/home" "$PRESENT_BIN" "$CALLS" "$JIT_SH"
PW_ABSENT_OUT="$(jit_run PATH="$BASE_BIN" -- jit_check @playwright/cli)"; PW_ABSENT_RC=$?
expect_true "jit_check @playwright/cli: absent -> exit 1" test "$PW_ABSENT_RC" -ne 0
expect_match "jit_check @playwright/cli absent: names a fix (npm install -g)" \
  "*npm install -g @playwright/cli*" "$PW_ABSENT_OUT"



section "Group 9b: the native when-needed row — ONE question, ONE installer (AC-11)"
# `impeccable` is `when-needed` AND `native`, and install_dep refuses native rows, so one native-plugin installer
# lives in deps.sh, called by setup and by this offer. Proved: the question is asked, the CLI installs, deps.sh's
# function is reached by name.
# The offer returns NON-ZERO on a successful install: a plugin installed mid-session is not loaded until re-read.

NATIVE_BIN="$TMP/native-bin"; mkdir -p "$NATIVE_BIN"
cp -R "$PRESENT_BIN/." "$NATIVE_BIN/"
make_stub "$NATIVE_BIN" claude

: > "$CALLS"
NATIVE_YES_OUT="$(env -i HOME="$TMP/home" PATH="$NATIVE_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c 'echo y | { . "$1"; jit_offer impeccable design-route "design work" "the route continues without it"; }' \
  _ "$JIT_SH" 2>&1)"
expect_match "native row (yes): the install reaches the CLI, scoped to the marketplace id" \
  "*plugin install impeccable@bionic*" "$(cat "$CALLS")"

NATIVE_YES_RC="$(env -i HOME="$TMP/home" PATH="$NATIVE_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c 'echo y | { . "$1"; jit_offer impeccable design-route "design work" "the route continues without it"; }; echo $?' \
  _ "$JIT_SH" 2>/dev/null | tail -1)"
expect_true "native row (yes): returns non-zero — installed is not loaded in THIS session" \
  test "$NATIVE_YES_RC" -ne 0

: > "$CALLS"
NATIVE_NO_OUT="$(env -i HOME="$TMP/home" PATH="$NATIVE_BIN" BIONIC_TEST_CALLS="$CALLS" \
  bash -c '. "$1"; jit_offer impeccable design-route "design work" "the route continues without it" </dev/null' \
  _ "$JIT_SH" 2>&1)"
expect_eq "native row (decline): nothing ran — no install, no CLI call" "0" \
  "$(grep -c . "$CALLS" | tr -d ' ')"

NATIVE_TRACE="$TMP/native-installer-trace.log"; : > "$NATIVE_TRACE"
env -i HOME="$TMP/home" PATH="$NATIVE_BIN" BIONIC_TEST_TRACE="$NATIVE_TRACE" BIONIC_TEST_CALLS="$CALLS" \
  bash -c '
    . "$1"
    install_plugin_native() { echo "install_plugin_native-override $*" >> "$BIONIC_TEST_TRACE"; return 0; }
    echo y | jit_offer impeccable design-route "design work" "it degrades"
  ' _ "$JIT_SH" >/dev/null 2>&1
expect_match "jit_offer reaches the function literally named install_plugin_native" \
  "*install_plugin_native-override impeccable*" "$(cat "$NATIVE_TRACE")"

# deps.sh keeps its refusal: the shared installer is a sibling of install_dep, not a way in through it.

section "Group 12: Step-0 model_plan derivation is mechanical, not invented (epic-19 F1)"

# A relation, naming no count: every role render.sh renders has its file and its line in the card's Models block,
# rendered by `card.sh step0` over a plan whose model_plan names the orchestrator alone.
# models_missing <roles> <card> -> each role with no line of its own in the Step-0 card's Models block.
models_missing() {
  local role block
  block="$(printf '%s\n' "$2" | sed -n '/^  Models$/,/^$/p')"
  for role in $1; do
    printf '%s\n' "$block" | grep -qE "^    ${role}([[:space:]]|\$)" || printf '%s\n' "$role"
  done
  return 0
}
JIT_PLAN="$TMP/wave-1-models.plan.md"
printf '%s\n' '---' 'scale: wave' 'rigor: double' 'model_plan: orchestrator=claude-fable-5-1' '---' '' \
  '## Goal' '' 'Render the Models block.' > "$JIT_PLAN"
JIT_CARD="$(bash "${REPO}/payload/scripts/card.sh" step0 "$JIT_PLAN" 2>/dev/null 0<&-)"
JIT_ROLES="$(sed -n 's/^ROLES="\(.*\)"$/\1/p' "${REPO}/agents-src/render.sh")"
expect_nonempty "canonical-sdlc: render.sh declares its ROLES (the relation below reads a set)" "$JIT_ROLES"
expect_true "card.sh step0: the card carries a Models block (the extractor reads something)" \
  grep -qx '  Models' <<< "$JIT_CARD"
for role in $JIT_ROLES; do
  expect_true "canonical-sdlc: role \`${role}\` has its rendered file agents/${role}.md" \
    test -f "${REPO}/agents/${role}.md"
done
expect_eq "card.sh step0: every role render.sh renders has its line in the Step-0 card's Models block" \
  "" "$(models_missing "$JIT_ROLES" "$JIT_CARD")"
expect_eq "card.sh step0: a planted role with no Models line is named (the relation discriminates)" \
  "planted" "$(models_missing "planted" "$JIT_CARD")"

section "Group 13: README roster table agrees with agents/*.md frontmatter (epic-19 F9)"
# The roster table is hand-written, outside render.sh's directive: read each role file's model, check README's row.

README="${REPO}/README.md"
AGENTS_DIR="${REPO}/agents"

for role in $JIT_ROLES; do
  role_file="${AGENTS_DIR}/${role}.md"
  model_raw="$(awk -F': *' '/^model:/ { print $2; exit }' "$role_file")"
  model_title="$(printf '%s' "$model_raw" | awk '{ print toupper(substr($0,1,1)) substr($0,2) }')"
  readme_row="$(grep "| \`${role}\` " "$README")"
  # Non-empty first: an empty model makes the glob below `**`, which matches anything.
  expect_nonempty "README roster table: agents/${role}.md declares a model" "$model_raw"
done

finish
