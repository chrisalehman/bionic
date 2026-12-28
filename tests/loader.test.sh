#!/bin/bash
# tests/loader.test.sh — the one loader idiom.
# Under test: payload/scripts/lib/loader.sh, whose block between `# --- bionic-loader/v2 BEGIN` and `# --- bionic-loader/v2 END`
# defines the walk, `bionic_load`, and the two calls a hook makes when nothing was found; `bionic_loader_pin` prints the stub
# every hook carries. The suite writes the printed stub into a throwaway hook, lays loader.sh beside it as an install or the
# repository does, and runs it, because `$0` is the walk's first input. Sourcing loader.sh runs nothing.
# Candidates, later ones evaluated only when earlier ones fail: (1) beside the hook, as `../scripts/lib` (installed) or
# `../payload/scripts/lib` (this repo, where payload/hooks is a symlink and `$0` is textual), neither costing jq nor the
# registry; (2) the marketplace source tree the install registry names for this plugin; (3) the newest version directory
# of that marketplace's plugin cache, by three-integer compare (1.10.0 beats 1.3.2).
# Every run overrides HOME and BIONIC_PLUGINS_DIR into a per-run `mktemp -d`; the real ~/.claude is never read.
# bionic_need <lib> <marker> loads a sibling library once:
#   §NEED   a marker already defined loads nothing and answers 0; the library folder a hook resolved
#           (BIONIC_LIB) is preferred over the loader's own folder; with none resolved, or a resolved folder
#           that lacks the library, the loader's own folder serves; a library that is nowhere, or that is
#           there and does not define the marker, answers nonzero and leaves the marker undefined; a
#           library's own output is swallowed; sourcing the loader sets no BIONIC_LIB. The loader's own folder
#           is the one it was sourced from, found under a PATH holding only bash and after the caller moves,
#           whether it was sourced by an absolute, a relative or a bare path; neither a value an outer shell
#           exported nor the folder of an earlier copy is read in its place.
# Usage: bash tests/loader.test.sh
#   BIONIC_LOADER_LIB_UNDER_TEST=/tmp/mutant/loader.sh bash tests/loader.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/notify-channel.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
LOADER_LIB="${BIONIC_LOADER_LIB_UNDER_TEST:-${PAYLOAD}/scripts/lib/loader.sh}"

MARK_BEGIN='# --- bionic-loader/v2 BEGIN'
MARK_END='# --- bionic-loader/v2 END'

eq()   { if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "want [$3] got [$2]"; fi; }

if [ ! -r "$LOADER_LIB" ]; then
  echo "FAIL: loader library not readable at $LOADER_LIB"
  echo "Gating: 0/1 passed"
  exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/bionic-loader.XXXXXX")" || exit 1
trap 'rm -rf "$WORK"' EXIT
FAKE_HOME="$WORK/nohome"; mkdir -p "$FAKE_HOME"

BLOCK="$WORK/stub.txt"
( set +u; . "$LOADER_LIB" && bionic_loader_pin ) > "$BLOCK" 2>"$WORK/pin.err"
if grep -qF '. "$_bl_l"; bionic_load' "$BLOCK"; then
  ok "0.1 bionic_loader_pin prints the stub that sources the loader"
else
  no "0.1 bionic_loader_pin prints the stub that sources the loader" "got: $(head -3 "$BLOCK"); stderr: $(cat "$WORK/pin.err")"
fi
eq "0.2 the stub carries no block mark" "$(grep -c -- '^# --- bionic-loader/v2' "$BLOCK")" "0"
eq "0.3 loader.sh holds one marker pair" "$(grep -c -- "^${MARK_BEGIN}\$" "$LOADER_LIB") $(grep -c -- "^${MARK_END}\$" "$LOADER_LIB")" "1 1"
# Sourcing the loader defines functions and runs nothing; in particular it sets no BIONIC_LIB.
if ( set +u; . "$LOADER_LIB" >/dev/null 2>&1; [ -z "${BIONIC_LIB:-}" ] && [ -z "${BIONIC_LIB_MISSING:-}" ] && declare -F bionic_load >/dev/null ); then
  ok "0.6 sourcing loader.sh defines the walk and does not run it"
else
  no "0.6 sourcing loader.sh defines the walk and does not run it" "BIONIC_LIB/BIONIC_LIB_MISSING set on source, or no bionic_load"
fi

REPORT_TAIL='echo "LIB=${BIONIC_LIB}"; echo "MISSING=${BIONIC_LIB_MISSING}"; echo "CANDS=${BIONIC_LIB_CANDS}"'
mkhook() {
  mkdir -p "$1/hooks"
  if [ "${3:-scripts/lib}" != none ]; then mkdir -p "$1/${3:-scripts/lib}"; cp "$LOADER_LIB" "$1/${3:-scripts/lib}/loader.sh"; fi
  {
    echo '#!/bin/bash'
    echo 'set -u'
    echo 'BIONIC_LIB_WANT="git-argv.sh"'
    cat "$BLOCK"
    printf '%s\n' "$2"
  } > "$1/hooks/probe.sh"
  chmod +x "$1/hooks/probe.sh"
}
runhook() {
  _r="$1"; _pd="$2"; _pp="$3"; shift 3
  if [ -n "$_pp" ]; then
    env HOME="$FAKE_HOME" BIONIC_PLUGINS_DIR="$_pd" PATH="$_pp:$PATH" bash "$_r/hooks/probe.sh" "$@"
  else
    env HOME="$FAKE_HOME" BIONIC_PLUGINS_DIR="$_pd" bash "$_r/hooks/probe.sh" "$@"
  fi
}
field() { grep "^$2=" "$1" | head -1 | sed "s/^$2=//"; }

# The loud jq shim: any call to jq writes a marker and dies with 99.
SHIM_BIN="$WORK/shim-bin"; mkdir -p "$SHIM_BIN"
JQ_MARK="$WORK/jq-was-called"
cat > "$SHIM_BIN/jq" <<SHIM
#!/bin/sh
echo "jq called with: \$*" >> "$JQ_MARK"
echo "LOADER TEST: jq must not run on the candidate-(1) path" >&2
exit 99
SHIM
chmod +x "$SHIM_BIN/jq"

mkhook "$WORK/parse" "$REPORT_TAIL"
if bash -n "$WORK/parse/hooks/probe.sh" 2>"$WORK/parse.err"; then
  ok "0.7 the stub parses as bash inside a hook"
else
  no "0.7 the stub parses as bash inside a hook" "$(cat "$WORK/parse.err")"
fi

A1="$WORK/a1"; mkdir -p "$A1/scripts/lib"; : > "$A1/scripts/lib/git-argv.sh"
mkhook "$A1" "$REPORT_TAIL"
rm -f "$JQ_MARK"
runhook "$A1" "$WORK/a1-plugins" "$SHIM_BIN" > "$WORK/a1.out" 2>"$WORK/a1.err"; A1RC=$?
eq "A1.1 installed spelling: hook exits 0"     "$A1RC" "0"
eq "A1.2 installed spelling: BIONIC_LIB"       "$(field "$WORK/a1.out" LIB)" "$A1/hooks/../scripts/lib"
eq "A1.3 installed spelling: nothing missing"  "$(field "$WORK/a1.out" MISSING)" ""
if [ -f "$JQ_MARK" ]; then
  no "A1.4 candidates (2)/(3) never evaluated" "jq ran: $(cat "$JQ_MARK")"
else
  ok "A1.4 candidates (2)/(3) never evaluated"
fi

A2="$WORK/a2"; mkdir -p "$A2/payload/scripts/lib"; : > "$A2/payload/scripts/lib/git-argv.sh"
mkhook "$A2" "$REPORT_TAIL" payload/scripts/lib
rm -f "$JQ_MARK"
runhook "$A2" "$WORK/a2-plugins" "$SHIM_BIN" > "$WORK/a2.out" 2>"$WORK/a2.err"; A2RC=$?
eq "A2.1 repo spelling: hook exits 0"    "$A2RC" "0"
eq "A2.2 repo spelling: BIONIC_LIB"      "$(field "$WORK/a2.out" LIB)" "$A2/hooks/../payload/scripts/lib"
if [ -f "$JQ_MARK" ]; then
  no "A2.3 repo spelling is still class (1) — no jq" "jq ran: $(cat "$JQ_MARK")"
else
  ok "A2.3 repo spelling is still class (1) — no jq"
fi

# A3 — the shim is reachable, so A1 and A2 cannot pass on a walk that never consults the registry.
A3="$WORK/a3"; mkhook "$A3" "$REPORT_TAIL"
A3PD="$WORK/a3-plugins"; mkdir -p "$A3PD"
printf '%s\n' '{"plugins":{"bionic@bionic":[{"installPath":"/nowhere"}]}}' > "$A3PD/installed_plugins.json"
rm -f "$JQ_MARK"
runhook "$A3" "$A3PD" "$SHIM_BIN" > "$WORK/a3.out" 2>"$WORK/a3.err"
if [ -f "$JQ_MARK" ]; then
  ok "A3.1 the jq shim is reachable when the registry IS consulted"
else
  no "A3.1 the jq shim is reachable when the registry IS consulted" "shim never fired — A1.4/A2.3 prove nothing"
fi

B="$WORK/b"; mkhook "$B" "$REPORT_TAIL"
BPD="$WORK/b-plugins"; mkdir -p "$BPD"
BSRC="$WORK/b-src"; mkdir -p "$BSRC/payload/scripts/lib"; : > "$BSRC/payload/scripts/lib/git-argv.sh"
printf '%s\n' '{"plugins":{"bionic@bionic-fork":[{"installPath":"/nowhere"}],"other@elsewhere":[{}]}}' > "$BPD/installed_plugins.json"
jq -n --arg p "$BSRC" '{"bionic-fork":{"source":{"source":"directory","path":$p}},"elsewhere":{"source":{"source":"github","repo":"x/y"}}}' > "$BPD/known_marketplaces.json"
runhook "$B" "$BPD" "" > "$WORK/b.out" 2>"$WORK/b.err"; BRC=$?
eq "B.1 registry source path: hook exits 0" "$BRC" "0"
eq "B.2 registry source path chosen"        "$(field "$WORK/b.out" LIB)" "$BSRC/payload/scripts/lib"
eq "B.3 nothing missing"                    "$(field "$WORK/b.out" MISSING)" ""

C="$WORK/c"; mkhook "$C" "$REPORT_TAIL"
CPD="$WORK/c-plugins"; mkdir -p "$CPD"
printf '%s\n' '{"plugins":{"bionic@bionic-fork":[{"installPath":"/nowhere"}]}}' > "$CPD/installed_plugins.json"
# A registry entry whose source tree does not exist: candidate (2) must fail, not throw.
jq -n --arg p "$WORK/c-absent" '{"bionic-fork":{"source":{"source":"directory","path":$p}}}' > "$CPD/known_marketplaces.json"
for v in 1.3.2 1.10.0; do mkdir -p "$CPD/cache/bionic-fork/bionic/$v/scripts/lib"; : > "$CPD/cache/bionic-fork/bionic/$v/scripts/lib/git-argv.sh"; done
mkdir -p "$CPD/cache/bionic-fork/bionic/not-a-version"
runhook "$C" "$CPD" "" > "$WORK/c.out" 2>"$WORK/c.err"; CRC=$?
eq "C.1 cache fallback: hook exits 0" "$CRC" "0"
eq "C.2 1.10.0 beats 1.3.2 (three-int, not lexical)" \
   "$(field "$WORK/c.out" LIB)" "$CPD/cache/bionic-fork/bionic/1.10.0/scripts/lib"

C2="$WORK/c2"; mkhook "$C2" "$REPORT_TAIL"
C2PD="$WORK/c2-plugins"; mkdir -p "$C2PD"
printf '%s\n' '{"plugins":{"bionic@bionic-fork":[{"installPath":"/nowhere"}]}}' > "$C2PD/installed_plugins.json"
jq -n --arg p "$WORK/c-absent" '{"bionic-fork":{"source":{"source":"directory","path":$p}}}' > "$C2PD/known_marketplaces.json"
mkdir -p "$C2PD/cache/bionic-fork/bionic/1.3.2/scripts/lib"; : > "$C2PD/cache/bionic-fork/bionic/1.3.2/scripts/lib/git-argv.sh"
runhook "$C2" "$C2PD" "" > "$WORK/c2.out" 2>"$WORK/c2.err"
eq "C.3 control: a lone 1.3.2 is selected" \
   "$(field "$WORK/c2.out" LIB)" "$C2PD/cache/bionic-fork/bionic/1.3.2/scripts/lib"

D="$WORK/d"; mkhook "$D" "$REPORT_TAIL"
DPD="$WORK/d-plugins"; mkdir -p "$DPD"
runhook "$D" "$DPD" "" > "$WORK/d.out" 2>"$WORK/d.err"; DRC=$?
eq "D.1 all candidates missing: the walk does not exit"  "$DRC" "0"
eq "D.2 BIONIC_LIB empty"                             "$(field "$WORK/d.out" LIB)" ""
eq "D.3 BIONIC_LIB_MISSING names the wanted library"  "$(field "$WORK/d.out" MISSING)" "git-argv.sh"
DCANDS="$(field "$WORK/d.out" CANDS)"
case "$DCANDS" in
  *"$D/hooks/../scripts/lib"*) ok "D.4 candidate list records what was tried" ;;
  *) no "D.4 candidate list records what was tried" "CANDS=[$DCANDS]" ;;
esac

# A hook may want more than one basename; a candidate qualifies only when it holds all of them.
H1="$WORK/h1"; mkdir -p "$H1/scripts/lib"; : > "$H1/scripts/lib/git-argv.sh"
mkdir -p "$H1/payload/scripts/lib"; : > "$H1/payload/scripts/lib/git-argv.sh"; : > "$H1/payload/scripts/lib/cmd-class.sh"
mkdir -p "$H1/hooks"; cp "$LOADER_LIB" "$H1/scripts/lib/loader.sh"
{ echo '#!/bin/bash'; echo 'set -u'; echo 'BIONIC_LIB_WANT="git-argv.sh cmd-class.sh"'; cat "$BLOCK"; printf '%s\n' "$REPORT_TAIL"; } > "$H1/hooks/probe.sh"
runhook "$H1" "$WORK/h1-plugins" "" > "$WORK/h1.out" 2>"$WORK/h1.err"
eq "H.1 a partial directory is skipped; the complete one wins" \
   "$(field "$WORK/h1.out" LIB)" "$H1/hooks/../payload/scripts/lib"

# jq absent entirely: the healing path degrades to MISSING quietly.
H2="$WORK/h2"; mkhook "$H2" "$REPORT_TAIL"
H2PD="$WORK/h2-plugins"; mkdir -p "$H2PD"
printf '%s\n' '{"plugins":{"bionic@bionic":[{"installPath":"/nowhere"}]}}' > "$H2PD/installed_plugins.json"
# A realistic no-jq PATH: every other tool is present, so only jq's absence is tested.
NOJQ_BIN="$WORK/nojq-bin"; mkdir -p "$NOJQ_BIN"
for t in dirname sed head cat printf env; do
  _p="$(command -v "$t" 2>/dev/null)" && ln -sf "$_p" "$NOJQ_BIN/$t"
done
if command -v jq >/dev/null 2>&1 && [ ! -e "$NOJQ_BIN/jq" ]; then
  ok "H.0 the no-jq fixture really lacks jq"
else
  no "H.0 the no-jq fixture really lacks jq"
fi
env HOME="$FAKE_HOME" BIONIC_PLUGINS_DIR="$H2PD" PATH="$NOJQ_BIN" /bin/bash "$H2/hooks/probe.sh" > "$WORK/h2.out" 2>"$WORK/h2.err"; H2RC=$?
eq "H.2 no jq on PATH: the walk still exits 0"        "$H2RC" "0"
eq "H.3 no jq on PATH: BIONIC_LIB_MISSING is set"      "$(field "$WORK/h2.out" MISSING)" "git-argv.sh"
eq "H.4 no jq on PATH: nothing leaks to stderr"        "$(cat "$WORK/h2.err")" ""

E="$WORK/e"; mkhook "$E" 'loader_fail_open "farm-out-reminder"; echo "REACHED-PAST-FAIL-OPEN"'
runhook "$E" "$WORK/e-plugins" "" > "$WORK/e.out" 2>"$WORK/e.err"; ERC=$?
eq "E.1 fail_open exits 0"                "$ERC" "0"
eq "E.2 fail_open writes nothing to stdout" "$(cat "$WORK/e.out")" ""
eq "E.3 fail_open prints exactly one stderr line" "$(wc -l < "$WORK/e.err" | tr -d ' ')" "1"
EMSG="$(cat "$WORK/e.err")"
for needle in "farm-out-reminder" "git-argv.sh" "$E/hooks/../scripts/lib" "/bionic:doctor"; do
  case "$EMSG" in
    *"$needle"*) ok "E.4 fail_open line names: $needle" ;;
    *) no "E.4 fail_open line names: $needle" "line=[$EMSG]" ;;
  esac
done

F="$WORK/f"; mkhook "$F" 'loader_fail_closed "protect-main" "$1"; echo "REACHED-PAST-FAIL-CLOSED"'
FROOT="$(cd "$F" && pwd -P)"
FPD="$WORK/f-plugins"; mkdir -p "$FPD"
runhook "$F" "$FPD" "" "claude plugin update bionic@bionic" > "$WORK/f.out" 2>"$WORK/f.err"
eq "F.1 the closed call refuses even a repair command: the wall matches those before calling it" "$?" "2"

# The refusal is one line in the renderer's format: this wall spells it without scripts/lib/refuse.sh, which is inside the library it reports missing.
runhook "$F" "$FPD" "" "git push" > "$WORK/f6.out" 2>"$WORK/f6.err"
FMSG="$(cat "$WORK/f6.err")"
eq "F.10a the refusal is exactly one line" "$(wc -l < "$WORK/f6.err" | tr -d ' ')" "1"
if printf '%s' "$FMSG" | /usr/bin/grep -qE '^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$'; then
  ok "F.10b …in AC-E1.3's shape"
else
  no "F.10b …in AC-E1.3's shape" "line=[$FMSG]"
fi

# The detail is behind the knob: without it the four repair commands are not on the user stream, with it they are.
for needle in \
  "claude plugin update bionic@bionic" \
  "claude plugin install bionic@bionic" \
  "bash $FROOT/scripts/doctor.sh" \
  "bash $FROOT/scripts/setup.sh" \
  "git-argv.sh"; do
  case "$FMSG" in
    *"$needle"*) no "F.10d the one-line refusal does NOT carry: $needle" ;;
    *) ok "F.10d the one-line refusal does NOT carry: $needle" ;;
  esac
done
env HOME="$FAKE_HOME" BIONIC_PLUGINS_DIR="$FPD" BIONIC_WALL_VERBOSE=1 \
  bash "$F/hooks/probe.sh" "git push" > "$WORK/f7.out" 2>"$WORK/f7.err"; FVRC=$?
FVMSG="$(cat "$WORK/f7.err")"
eq "F.10e BIONIC_WALL_VERBOSE=1 still refuses (exit 2)" "$FVRC" "2"
if printf '%s' "$FVMSG" | head -1 | /usr/bin/grep -qE '^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$'; then
  ok "F.10f …with the same one line first"
else
  no "F.10f …with the same one line first" "line=[$(printf '%s' "$FVMSG" | head -1)]"
fi
for needle in \
  "git-argv.sh" \
  "claude plugin update bionic@bionic" \
  "claude plugin install bionic@bionic" \
  "bash $FROOT/scripts/doctor.sh" \
  "bash $FROOT/scripts/setup.sh"; do
  case "$FVMSG" in
    *"$needle"*) ok "F.10g …and the detail names: $needle" ;;
    *) no "F.10g …and the detail names: $needle" ;;
  esac
done

# The name is bounded: the loader truncates in pure bash so the longest caller still fits the 100-column line.
F2="$WORK/f2"; mkhook "$F2" 'loader_fail_closed "canonical-sdlc-evidence-gate" "$1"'
runhook "$F2" "$FPD" "" "git push" > "$WORK/f8.out" 2>"$WORK/f8.err"
F2MSG="$(cat "$WORK/f8.err")"
F2COLS="$( . "$PAYLOAD/scripts/lib/width.sh"; bionic_cols "$F2MSG" )"
eq "F.10h the longest caller's line is still inside the 100-column budget" \
  "$([ "${F2COLS:-999}" -le 100 ] && echo yes || echo no)" "yes"
case "$F2MSG" in
  *"canonical-sdlc-evidence-…"*) ok "F.10i …because the name is truncated with an ellipsis, not dropped" ;;
  *) no "F.10i …because the name is truncated with an ellipsis, not dropped" "line=[$F2MSG]" ;;
esac
case "$(cat "$WORK/f6.out")" in
  *REACHED-PAST-FAIL-CLOSED*) no "F.11 a refusal does not fall through to the hook body" ;;
  *) ok "F.11 a refusal does not fall through to the hook body" ;;
esac


G="$WORK/g"; mkdir -p "$G/scripts/lib"
printf '%s\n' 'echo "SOURCED-THE-LIBRARY"' > "$G/scripts/lib/git-argv.sh"
mkhook "$G" 'loader_fail_closed "protect-main" "$1"'
runhook "$G" "$WORK/g-plugins" "" "git push" > "$WORK/g.out" 2>"$WORK/g.err"; GRC=$?
eq "G.1 the walk itself never sources the library" "$(cat "$WORK/g.out")" ""
eq "G.2 with a library present, fail_closed is the caller's choice and refuses" "$GRC" "2"

N="$WORK/n"; mkhook "$N" "$REPORT_TAIL" none
runhook "$N" "$WORK/n-plugins" "" > "$WORK/n.out" 2>"$WORK/n.err"; NRC=$?
eq "N.1 no loader: the stub does not exit" "$NRC" "0"
eq "N.2 …BIONIC_LIB empty, the first wanted name missing" "$(field "$WORK/n.out" LIB)|$(field "$WORK/n.out" MISSING)" "|git-argv.sh"
eq "N.3 …and the candidates are the two places beside the hook" "$(field "$WORK/n.out" CANDS)" "$N/hooks/../scripts/lib, $N/hooks/../payload/scripts/lib"
for call in 'loader_fail_closed "canonical-sdlc-governing-skill"' 'loader_fail_closed "stop"' 'loader_fail_open "engage"'; do
  mkhook "$WORK/nl" "$call" none; mkhook "$WORK/ll" "$call"
  runhook "$WORK/nl" "$WORK/n-plugins" "" > /dev/null 2>"$WORK/nl.err"; NLRC=$?
  runhook "$WORK/ll" "$WORK/n-plugins" "" > /dev/null 2>"$WORK/ll.err"; LLRC=$?
  sed "s#$WORK/ll/#$WORK/nl/#g" "$WORK/ll.err" > "$WORK/ll.norm"
  expect_nonempty "N.4 $call: the loader's own line is read" "$(cat "$WORK/ll.err")"
  eq "N.5 $call: with no loader, the same exit and the same line as the loader's" "$NLRC $(cat "$WORK/nl.err")" "$LLRC $(cat "$WORK/ll.norm")"
done

S_LIB="$WORK/s-lib"; S_LOG="$WORK/s-sourced"
cp -R "$PAYLOAD/scripts/lib" "$S_LIB"
for s_f in "$S_LIB"/*.sh; do
  { printf 'printf "%%s\\n" "%s" >> "%s"\n' "${s_f##*/}" "$S_LOG"; cat "$s_f"; } > "$s_f.new" && mv "$s_f.new" "$s_f"
done
S_SETUP="$PAYLOAD/scripts/setup.sh"
s_run() {
  : > "$S_LOG"
  env -i HOME="$FAKE_HOME" PATH=/usr/bin:/bin TMPDIR="$WORK" BIONIC_LIB_DIR="$S_LIB" \
    BIONIC_PLUGINS_DIR="$WORK/s-plugins" /bin/bash "$S_SETUP" "$@" </dev/null 2>&1
}
s_sourced() { wc -l < "$S_LOG" | tr -d ' '; }

S_OUT="$(s_run --list)"
case "$S_OUT" in *claude-proxy*) ok "S.0a --list on the instrumented copy prints the roster" ;;
  *) no "S.0a --list on the instrumented copy prints the roster" "out=[$S_OUT]" ;; esac
case "$(cat "$S_LOG")" in *checks.sh*) ok "S.0b the log names checks.sh when the door sources it" ;;
  *) no "S.0b the log names checks.sh when the door sources it" "log=[$(cat "$S_LOG")]" ;; esac

S_OUT="$(s_run --only nosuchitem)"; S_RC=$?
eq "S.1b …exit 2" "$S_RC" "2"
case "$(cat "$S_LOG")" in *checks.sh*) ok "S.1c …and the roster check sources the library it reads" ;;
  *) no "S.1c …and the roster check sources the library it reads" "log=[$(cat "$S_LOG")]" ;; esac

S_OUT="$(s_run --help)"; S_RC=$?
eq "S.2b …exit 2" "$S_RC" "2"
eq "S.2c start-up ceiling: --help sources no library" "$(s_sourced)" "0"

S_OUT="$(s_run --only claude-proxy --bogus)"; S_RC=$?
eq "S.3b …exit 2" "$S_RC" "2"
eq "S.3c start-up ceiling: the unknown flag sources no library" "$(s_sourced)" "0"

S_OUT="$(s_run --only)"; S_RC=$?
eq "S.4b …exit 2" "$S_RC" "2"
eq "S.4c start-up ceiling: --only with no name sources no library" "$(s_sourced)" "0"

S_OUT="$(s_run --all --only claude-proxy)"; S_RC=$?
eq "S.5b …exit 2" "$S_RC" "2"
eq "S.5c start-up ceiling: --all with --only sources no library" "$(s_sourced)" "0"

S_OUT="$(s_run --only)"
S_OUT="$(s_run --only=)"; S_RC=$?
eq "E.1b …exit 2" "$S_RC" "2"
eq "E.1c …and sources no library" "$(s_sourced)" "0"
S_OUT="$(s_run --all --only=)"; S_RC=$?
eq "E.1e …exit 2" "$S_RC" "2"

E_REMOVE="$PAYLOAD/scripts/remove.sh"
e_rm_run() {
  env -i HOME="$FAKE_HOME" PATH=/usr/bin:/bin TMPDIR="$WORK" BIONIC_PLUGINS_DIR="$WORK/s-plugins" \
    /bin/bash "$E_REMOVE" "$@" </dev/null 2>&1
}
S_OUT="$(e_rm_run --only)"; S_RC=$?
eq "E.0c …exit 2" "$S_RC" "2"
S_OUT="$(e_rm_run --only=)"; S_RC=$?
eq "E.2b …exit 2" "$S_RC" "2"
S_OUT="$(e_rm_run --all --only=)"; S_RC=$?
eq "E.2d …exit 2" "$S_RC" "2"

RN_HOME="$WORK/rn-home"; channel_on "$RN_HOME/.claude"
printf '80\n' > "$RN_HOME/.claude/bionic/share"
rn_run() {
  local ans="$1"; shift
  printf '%s\n' "$ans" | env -i HOME="$RN_HOME" PATH=/usr/bin:/bin TMPDIR="$WORK" TERM=dumb \
    /bin/bash "$E_REMOVE" "$@" 2>&1
}
RN_LIST="$(rn_run n --list)"
case "$RN_LIST" in *claude-proxy*) ok "RN.0 --list prints the roster (the extractor reads)" ;; *) no "RN.0 --list prints the roster (the extractor reads)" "out=[$RN_LIST]" ;; esac
case "$RN_LIST" in *notify*) ok "RN.1 the roster names the notify item" ;; *) no "RN.1 the roster names the notify item" "out=[$RN_LIST]" ;; esac
RN_NO="$(rn_run n --only notify)"
eq "RN.2 declined: the channel file stays" "yes" "$([ -f "$RN_HOME/.claude/bionic/notify" ] && echo yes || echo no)"
case "$RN_NO" in *"declined"*) ok "RN.2a …and the item says declined" ;; *) no "RN.2a …and the item says declined" "out=[$RN_NO]" ;; esac
RN_YES="$(rn_run y --only notify)"
eq "RN.3 consented: the channel file is gone" "no" "$([ -e "$RN_HOME/.claude/bionic/notify" ] && echo yes || echo no)"
case "$RN_YES" in *"bionic/notify"*) ok "RN.3a …and the item names the file it removed" ;; *) no "RN.3a …and the item names the file it removed" "out=[$RN_YES]" ;; esac
eq "RN.3b …and the share file beside it is untouched" "80" "$(cat "$RN_HOME/.claude/bionic/share" 2>/dev/null)"
RN_AGAIN="$(rn_run y --only notify)"
case "$RN_AGAIN" in *"already clean"*) ok "RN.4 with no channel file the item is already clean" ;; *) no "RN.4 with no channel file the item is already clean" "out=[$RN_AGAIN]" ;; esac
# One yes is on stdin, so a second question would leave its file.
RN_KEPT="$RN_HOME/.claude/bionic/notify.failed"
channel_on "$RN_HOME/.claude"; echo why > "$RN_KEPT"; rn_run y --only notify >/dev/null
eq "RN.5 one yes takes the channel file and the kept failure beside it" "$(ls "$RN_HOME/.claude/bionic" | grep notify)" ""
echo why > "$RN_KEPT"; RN_LEFT="$(rn_run y --only notify)"
eq "RN.6 a kept failure alone is asked about by its name, not called clean, and goes" \
  "$(grep -c 'Delete .*notify\.failed?' <<< "$RN_LEFT")|$(grep -c '— already clean' <<< "$RN_LEFT")|$([ -e "$RN_KEPT" ] && echo yes || echo no)" "1|0|no"

section "NEED: bionic_need <lib> <marker> loads a library once, preferring the folder a hook resolved"
# fails-when: the loader's own folder is tried before BIONIC_LIB, a defined marker is sourced over, a missing library
# or a library that lacks its marker answers 0, or the library's output reaches the caller.
NEED_OWN="$WORK/need-own"; NEED_HOOK="$WORK/need-hook"; NEED_BARE="$WORK/need-bare"
mkdir -p "$NEED_OWN" "$NEED_HOOK" "$NEED_BARE"
cp "$LOADER_LIB" "$NEED_OWN/loader.sh"
printf 'need_fn() { echo own; }\necho noise-own\necho noise-own-err >&2\n' > "$NEED_OWN/l.sh"
printf 'need_fn() { echo hook; }\necho noise-hook\n' > "$NEED_HOOK/l.sh"
printf 'other_fn() { :; }\n' > "$NEED_OWN/nomarker.sh"
need_run() {
  local out
  out="$(env -i PATH=/usr/bin:/bin HOME="$FAKE_HOME" HOOKLIB="$1" LIB="$2" MARK="$3" PRE="${4:-}" WORK_O="$WORK/need.out" /bin/bash -c '
    set -u
    . "'"$NEED_OWN"'/loader.sh"
    [ -z "$HOOKLIB" ] || BIONIC_LIB="$HOOKLIB"
    [ -z "$PRE" ] || eval "$MARK() { echo predefined; }"
    bionic_need "$LIB" "$MARK" >"$WORK_O" 2>&1; rc=$?; o="$(cat "$WORK_O")"
    a=none; declare -F need_fn >/dev/null 2>&1 && a="$(need_fn)"
    printf "%s|%s|%s" "$rc" "$a" "$o"' 2>&1)"
  printf '%s' "$out"
}
expect_eq "NEED.1 sourcing the loader sets no BIONIC_LIB" "unset" \
  "$(env -i PATH=/usr/bin:/bin /bin/bash -c 'set -u; . "'"$NEED_OWN"'/loader.sh"; [ -z "${BIONIC_LIB+x}" ] && echo unset || echo set')"
expect_eq "NEED.2 the folder a hook resolved is preferred, and its output is swallowed" "0|hook|" \
  "$(need_run "$NEED_HOOK" l.sh need_fn)"
expect_eq "NEED.3 with none resolved the loader's own folder serves, and its output is swallowed" "0|own|" \
  "$(need_run "" l.sh need_fn)"
expect_eq "NEED.4 a resolved folder that lacks the library falls back to the loader's own" "0|own|" \
  "$(need_run "$NEED_BARE" l.sh need_fn)"
expect_eq "NEED.5 a marker already defined answers 0 and sources nothing over it" "0|predefined|" \
  "$(need_run "$NEED_HOOK" l.sh need_fn predefined)"
expect_eq "NEED.6 a library nowhere answers nonzero and defines nothing" "1|none|" \
  "$(need_run "$NEED_HOOK" absent.sh need_fn)"
expect_eq "NEED.7 a library that does not define the marker answers nonzero" "1|none|" \
  "$(need_run "" nomarker.sh need_fn)"

# The loader's own folder is noted at source time with builtins: a caller may run under a PATH with no coreutils, and a
# relative path read at the call is read against the folder the caller has moved to. Cases run under /bin/bash and the PATH's bash.
# fails-when: bionic_need resolves its folder at the call (dirname absent: nothing loads; a relative source path
# after a cd: nothing found), or a folder an outer shell set, or one noted by an earlier copy, is trusted.
NEED_TWO="$WORK/need-two"; NEED_ONLY="$WORK/only-bash"
mkdir -p "$NEED_TWO" "$NEED_ONLY"
cp "$LOADER_LIB" "$NEED_TWO/loader.sh"
printf 'need_fn() { echo two; }\n' > "$NEED_TWO/l.sh"
need_at() {
  env -i PATH="$2" HOME="$FAKE_HOME" WORK_O="$WORK/need-at.out" "$1" -c '
    set -u
    cd "$1" || exit 9
    [ -z "$5" ] || export _bionic_loader_dir="$5"
    . "$2"
    [ -z "$4" ] || . "$4"
    cd "$3" || exit 9
    bionic_need l.sh need_fn >"$WORK_O" 2>&1; rc=$?
    o=""; while IFS= read -r l || [ -n "$l" ]; do o="$o$l"; done < "$WORK_O"
    a=none; declare -F need_fn >/dev/null 2>&1 && a="$(need_fn)"
    printf "%s|%s|%s" "$rc" "$a" "$o"' _ "$3" "$4" "$5" "${6:-}" "${7:-}" 2>&1
}
NEED_SHS="/bin/bash"
NEED_PATH_SH="$(command -v bash 2>/dev/null)" || NEED_PATH_SH=""
if [ -n "$NEED_PATH_SH" ] && [ "$("$NEED_PATH_SH" -c 'echo "$BASH_VERSION"')" != "$(/bin/bash -c 'echo "$BASH_VERSION"')" ]; then
  NEED_SHS="$NEED_SHS $NEED_PATH_SH"
fi
for NEED_SH in $NEED_SHS; do
  NV="bash $("$NEED_SH" -c 'echo "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}"')"
  ln -sf "$NEED_SH" "$NEED_ONLY/bash"
  expect_eq "NEED.8 ($NV) the only-bash PATH holds bash" "$NEED_ONLY/bash" \
    "$(env -i PATH="$NEED_ONLY" "$NEED_SH" -c 'command -v bash')"
  expect_eq "NEED.8 ($NV) the only-bash PATH holds no dirname" "absent" \
    "$(env -i PATH="$NEED_ONLY" "$NEED_SH" -c 'command -v dirname >/dev/null 2>&1 && echo present || echo absent')"
  expect_eq "NEED.9 ($NV) under a PATH holding only bash, with BIONIC_LIB unset, the loader's own folder serves" "0|own|" \
    "$(need_at "$NEED_SH" "$NEED_ONLY" / "$NEED_OWN/loader.sh" /)"
  expect_eq "NEED.10 ($NV) a loader sourced by a relative path still finds its folder after the caller moves" "0|own|" \
    "$(need_at "$NEED_SH" /usr/bin:/bin "$WORK" need-own/loader.sh /)"
  expect_eq "NEED.11 ($NV) a loader sourced by its bare name from its own folder finds it after the caller moves" "0|own|" \
    "$(need_at "$NEED_SH" "$NEED_ONLY" "$NEED_OWN" loader.sh /)"
  expect_eq "NEED.12 ($NV) a folder an outer shell exported under the loader's name is not trusted" "0|own|" \
    "$(need_at "$NEED_SH" "$NEED_ONLY" / "$NEED_OWN/loader.sh" / "" "$NEED_TWO")"
  expect_eq "NEED.13 ($NV) a loader sourced twice reads the folder of the copy sourced last" "0|two|" \
    "$(need_at "$NEED_SH" "$NEED_ONLY" "$WORK" need-own/loader.sh / need-two/loader.sh)"
done

finish
