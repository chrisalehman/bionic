#!/bin/bash
# Tests for what /bionic:version and /bionic:doctor say runs.
# §LOADED.
# A session started through bionic's rc line runs the checkout while the registry names the installed release; both read a
# live session's record first and print `bionic <v> (in place) · <commit> · <root>`.
# Usage: bash tests/doctor.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
VERSION_SH="${PAYLOAD}/scripts/version.sh"
DOCTOR_SH="${PAYLOAD}/scripts/doctor.sh"
[ -f "$VERSION_SH" ] && [ -f "$DOCTOR_SH" ] || { echo "doctor: version.sh or doctor.sh missing — suite refuses to run"; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "doctor: jq absent — suite cannot run"; exit 1; }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"
SID="11111111-2222-3333-4444-555555555555"

BIN="$TMP/bin"; mkdir -p "$BIN"
for t in bash sh env cat grep sed awk mkdir rm cp mv chmod stat readlink ls tr head tail sort uniq wc cut \
         jq mktemp find xargs shasum uname date touch diff cmp printf true false sleep dirname basename \
         realpath id ps df sysctl vm_stat git strings; do
  p="$(command -v "$t" 2>/dev/null)" && ln -sf "$p" "$BIN/$t"
done
printf '#!/bin/sh\nexit 1\n' > "$BIN/claude"; chmod +x "$BIN/claude"
RC_FILE="$TMP/dot.zshrc"; : > "$RC_FILE"

CO="$TMP/checkout"; mkdir -p "$CO/payload/.claude-plugin"
printf '{"name":"bionic","version":"9.9.9"}\n' > "$CO/payload/.claude-plugin/plugin.json"
git -C "$CO" init -q && git -C "$CO" add -A && git -C "$CO" -c user.email=t@t -c user.name=t commit -qm co
C="$(git -C "$CO" rev-parse HEAD)"; R="$CO/payload"

REG_SHA="0123456789abcdef0123456789abcdef01234567"
H="$TMP/home"; mkdir -p "$H/plugins" "$H/sessions" "$TMP/cache"
jq -nc '{bionic:{source:{source:"github",repo:"example/bionic"},installLocation:"/nowhere"}}' > "$H/plugins/known_marketplaces.json"
jq -nc --arg p "$TMP/cache" --arg s "$REG_SHA" '{plugins:{"bionic@bionic":[{installPath:$p,gitCommitSha:$s}]}}' > "$H/plugins/installed_plugins.json"

P="$TMP/proj"; mkdir -p "$P/.bionic/tmp"
printf '{"pid":%s,"sessionId":"%s","cwd":"%s","startedAt":0}\n' "$$" "$SID" "$P" > "$H/sessions/$$.json"
record() {  # <sid> [<commit>]
  { printf 'root=%s\n' "$R"; [ -n "${2:-}" ] && printf 'commit=%s\n' "$2"; printf 'started=2026-10-13T20:00:00Z\n'; } \
    > "$P/.bionic/tmp/loaded-$1.state"
}

run_version() {  # [sid]
  ( cd "$P" && HOME="$TMP" PATH="$BIN" BIONIC_CLAUDE_HOME="$H" CLAUDE_CODE_SESSION_ID="${1:-$SID}" \
      BIONIC_SHELL_RC="$RC_FILE" bash "$VERSION_SH" 2>/dev/null )
}
run_doctor() {  # [sid]
  ( cd "$P" && HOME="$TMP" PATH="$BIN" BIONIC_CLAUDE_HOME="$H" CLAUDE_CODE_SESSION_ID="${1:-$SID}" \
      BIONIC_SHELL_RC="$RC_FILE" BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>/dev/null )
}

section "LOADED — a live session's record naming root R at commit C"
record "$SID" "$C"
expect_eq "LV3 version.sh prints (in place) · C · R" "bionic 9.9.9 (in place) · ${C:0:8} · $R" "$(run_version)"
expect_no_match "LV4 …and the registry's sha is not on it" "*01234567*" "$(run_version)"
D1="$(run_doctor)"
expect_eq "LD2 doctor's header is the same line" "Bionic Doctor — bionic 9.9.9 (in place) · ${C:0:8} · $R" "$(printf '%s\n' "$D1" | awk 'NR==1')"

section "PRE — a startup file holding the retired block: the doctor names it; setup then remove leave it byte for byte"
printf 'export KEEP=1\n# ─── bionic:start ───\nalias claude="claude --x"\n# ─── bionic:end ───\n' > "$RC_FILE"; cp "$RC_FILE" "$TMP/rc.saved"
expect_contains "PRE1 the doctor names the old install and 2.5.0's setup" "old install in ~/dot.zshrc → install 2.5.0, run /bionic:setup once" "$(run_doctor)"
rc_item() { ( cd "$P" && HOME="$TMP" PATH="$BIN" BIONIC_CLAUDE_HOME="$H" BIONIC_SHELL_RC="$RC_FILE" bash "${PAYLOAD}/scripts/$1.sh" --only claude-proxy <<< y >/dev/null 2>&1 ); }
rc_item setup;  expect_contains "PRE2 setup writes the claude() block" "claude()" "$(cat "$RC_FILE")"
rc_item remove; cmp -s "$RC_FILE" "$TMP/rc.saved"; expect_status "PRE3 remove leaves the file equal to the saved copy" 0 "$?"

finish
