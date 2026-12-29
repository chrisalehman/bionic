#!/bin/bash
# tests/hook-timeout.test.sh — HOOKS NEVER TIME OUT, asserted as a COUNT THAT MUST NOT GROW WITH THE INPUT.
# A hook killed by its `timeout: 10` fails open. Each input below runs through the real hook twice, small and large of
# the same shape, and the shell commands the hook executes are counted (THE TRACER); the counts must be EQUAL, so a hook
# that walks its input in shell steps fails on any machine at any load. §DEADLINE to §LATE arm
# a deadline of a second or two and read what it did, never how long it took: a slowed wall answers, a late turn end ends.
# Each hook's bar on a long log, its target and a kept answer's cost are clocks load can pass, so tests/time-target-2.test.sh,
# which runs alone, holds them.
# Blind spot: one shell operation whose cost grows with its operand (`${v//pat/}`, a `${s:i:1}` walking UTF-8, a
# whole-string append, a quadratic awk) is ONE traced command at any size; a count cannot see it.
# Inputs are shaped, not just sized (quote density, match offset, multibyte length): a1/a2 governing-skill Edit of a
# 64 KB / 200 KB plan; b2-b4, c, d, e, f, g, k bash-walls commands (heredoc, quote-dense, `&&` chain, `python3 -c`).
# Every row runs under /bin/bash (3.2) and the newest bash on PATH, and asserts the verdict only the far side of its
# hot path gives, so an early exit cannot count equal.
# THE TRACER is a BASH_ENV prelude pointing xtrace at fd 87 with a marker in PS4; 3.2 lacks BASH_XTRACEFD, so its DEBUG
# trap writes the marker to fd 87 before each command and stderr stays the hook's. Each case runs once, traced, and every
# check reads that run. Markers are counted as bytes (`LC_ALL=C`): pipeline stages share
# the fd and a UTF-8 grep skipped a marker after half an em dash.
# §3 is the mutation control: copies of the hooks with a loop over the input planted count more on the large input, and
# the base hot lines that walked in shell steps, copied verbatim, do too, while the shipped hook counts the same.
# Fixture: the engaged project and envelopes are the shapes the hooks read; each hook gets its own
# TMPDIR so the kept evidence folds cannot follow another run. Every fixture size is asserted before a count is read.
# Usage: bash tests/hook-timeout.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"

WALLS_HOOK="${BIONIC_BASH_WALLS_UNDER_TEST:-${BIONIC_HOOKS_DIR}/bash-walls.sh}"
GS_HOOK="${BIONIC_GOVERNING_SKILL_UNDER_TEST:-${BIONIC_HOOKS_DIR}/canonical-sdlc-governing-skill.sh}"

command -v jq >/dev/null 2>&1      || { echo "hook-timeout: jq absent — suite cannot run"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "hook-timeout: python3 absent — suite cannot run"; exit 1; }
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/hook-timeout-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="7d1e2f3a-4b5c-4d6e-8f70-81a2b3c4d5e6"
ACTOR="aht4reader-0123456789abcdef"
FAKE_HOME="$SANDBOX/home"
HT_TMP="$SANDBOX/tmp"
mkdir -p "$FAKE_HOME" "$SANDBOX/in" "$HT_TMP"

# The count rows measure commands, not time: unless a hook under test is named, they run a copy of the payload whose
# hooks.json gives both walls a limit no input here reaches, so a loaded machine cannot cut a large
# input off at the wall's own deadline. The clock sections drive the shipped hooks.
HT_PLUG="$SANDBOX/plug"
if [ -z "${BIONIC_BASH_WALLS_UNDER_TEST:-}${BIONIC_GOVERNING_SKILL_UNDER_TEST:-}" ]; then
  mkdir -p "$HT_PLUG" && cp -RL "$BIONIC_SCRIPTS_DIR/payload/." "$HT_PLUG/" 2>/dev/null
  sed -i.bak -e '/\/bash-walls\.sh"/{n;s/[0-9][0-9]*/900/;}' -e '/\/canonical-sdlc-governing-skill\.sh"/{n;s/[0-9][0-9]*/900/;}' "$HT_PLUG/hooks/hooks.json"
  WALLS_HOOK="$HT_PLUG/hooks/bash-walls.sh"; GS_HOOK="$HT_PLUG/hooks/canonical-sdlc-governing-skill.sh"
fi
for _h in "$WALLS_HOOK" "$GS_HOOK"; do
  [ -f "$_h" ] || { echo "hook-timeout: no hook at $_h — suite refuses to run"; exit 1; }
  /bin/bash -n "$_h" || { echo "hook-timeout: $_h does not parse — suite refuses to run"; exit 1; }
done


. "$(dirname "$0")/lib/newest-bash.sh"
ht_version() { "$1" -c 'printf "%s" "$BASH_VERSION"' 2>/dev/null; }

NEWEST_BASH="$(ht_newest_bash)"
SHELLS="/bin/bash"
if [ -n "$NEWEST_BASH" ] && [ "$(ht_version "$NEWEST_BASH")" != "$(ht_version /bin/bash)" ]; then
  SHELLS="/bin/bash $NEWEST_BASH"
fi
OLD_IS_32=0
case "$(ht_version /bin/bash)" in 3.*) OLD_IS_32=1 ;; esac


HT_PRELUDE="$SANDBOX/xtrace-prelude.sh"
cat > "$HT_PRELUDE" <<'PRELUDE'
exec 87>>"$HT_TRACE_OUT"
if [ "${BASH_VERSINFO[0]}" -ge 5 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 1 ]; }; then
  PS4='+|HTCOUNT|${BASH_SOURCE##*/}:${LINENO}| '
  BASH_XTRACEFD=87
  set -x
else
  set -T
  trap 'printf "|HTCOUNT|\n" >&87' DEBUG
fi
PRELUDE

HT_RC=""; HT_OUT=""; HT_ERR=""; HT_N=""
# ht_run <shell> <script> <stdin-file> <cwd> [env assignment...] — one untraced run: HT_RC, HT_OUT, HT_ERR.
ht_run() {
  local sh="$1" script="$2" in="$3" cwd="$4"; shift 4
  ( cd "$cwd" && env HOME="$FAKE_HOME" TMPDIR="$HT_TMP" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
      BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" LANG=en_US.UTF-8 LC_ALL= LC_CTYPE= "$@" \
      "$sh" "$script" < "$in" > "$SANDBOX/.out" 2> "$SANDBOX/.err" )
  HT_RC=$?
  HT_OUT=$(cat "$SANDBOX/.out" 2>/dev/null); HT_ERR=$(cat "$SANDBOX/.err" 2>/dev/null)
}
# ht_warm <shell> <script> <stdin-file> <cwd> — once per hook and repo, an uncounted call: a hook's first call there writes
# state every later call reads (the seal's keys file, the gate's record), and both sizes of a count must read the same.
HT_WARM=" "
ht_warm() {
  case "$HT_WARM" in *" $2|$4 "*) return 0 ;; esac
  HT_WARM="$HT_WARM$2|$4 "; ht_run "$@"
}
# ht_count <shell> <script> <stdin-file> <cwd> — ht_run traced: HT_N (commands executed) too.
ht_count() {
  local tr="$SANDBOX/.trace"
  : > "$tr"
  ht_run "$@" HT_TRACE_OUT="$tr" BASH_ENV="$HT_PRELUDE"
  HT_N=$(LC_ALL=C grep -o '|HTCOUNT|' "$tr" 2>/dev/null | wc -l | tr -d ' ')
  rm -f "$tr"
}
ht_bytes() {  # <payload> -> the bytes of its command, or of the file an Edit names
  local c; c="$(jq -r '.tool_input.command // empty' "$1")"
  if [ -n "$c" ]; then printf '%s' "$c" | wc -c | tr -d ' '; else wc -c < "$(jq -r '.tool_input.file_path' "$1")" | tr -d ' '; fi
}


mk_repo() {  # <name> -> an engaged git repo on a feature branch
  local repo="$SANDBOX/$1"
  mkdir -p "$repo/.bionic/tmp" "$repo/.bionic/docs/plans/epic-01-demo" "$repo/.bionic/docs/record"
  git -C "$repo" init -q 2>/dev/null
  printf 'seed\n' > "$repo/README.md"
  git -C "$repo" add README.md
  git -C "$repo" commit -qm seed 2>/dev/null
  git -C "$repo" checkout -q -b feature/t4 2>/dev/null
  : > "$repo/.bionic/tmp/engaged-$SID.state"
  printf '%s' "$repo"
}

setup_section "the repos and the inputs"

[ ! -d "$HT_PLUG" ] || expect_eq "the count rows' copy holds both walls 897 s past their start (the copy's registration proved)" "897 897" \
  "$(/bin/bash -c '. "$1" && sc_deadline wall && printf "%s " "$SC_S" && sc_deadline guard && printf "%s" "$SC_S"' _ "$HT_PLUG/scripts/lib/ceilings.sh")"

R_GS="$(mk_repo gs)"
R_AGENT="$(mk_repo agent)"; : > "$R_AGENT/.bionic/tmp/roster-$SID.state"
R_COMMIT="$(mk_repo commit)"
R_CHAIN="$(mk_repo chain)"
# g's repo path holds `memory`, which sends every command through cmd_write_targets; BIONIC_CLAUDE_HOME names the store.
R_MEM="$(mk_repo memory)"
mkdir -p "$FAKE_HOME/.claude/projects/-x/memory"

# The evidence gate refuses a commit at Step 5 whose log holds no regression proof: c's witness.
bound_marker "$R_COMMIT" "$SID" "$(plan_fixture --current 5 "$R_COMMIT/.bionic/docs/plans/epic-01-demo/wave-01-c.plan.md" wave)"

GS_PLAN="$R_GS/.bionic/docs/plans/epic-01-demo/big.plan.md"
GS_PLAN_L="$R_GS/.bionic/docs/plans/epic-01-demo/bigger.plan.md"

python3 - "$SANDBOX/in" "$GS_PLAN" "$GS_PLAN_L" "$SID" "$ACTOR" "$R_GS" "$R_AGENT" "$R_COMMIT" "$R_CHAIN" "$R_MEM" <<'PY'
import json, sys
d, plan_s, plan_l, sid, actor, r_gs, r_agent, r_commit, r_chain, r_mem = sys.argv[1:11]
LARGE = 200000
meta = {}
def put(name, payload):
    json.dump(payload, open("%s/%s.json" % (d, name), "w"))

# -- a: a version-15 plan at step 3 whose Tasks table runs to 64 KB / 200 KB --
head = """---
governing-skill: superpowers:writing-plans
sdlc-step: 3
epic: epic-01-demo
wave: wave-01-x
canonical_sdlc_version: 15
intent: build
rigor: double
scale: wave
working-branch: wave/01-x
base-sha: abc1234
cleanup_on_finish: true
use_worktree: false
surface_type: none
language: none
has_ui: false
multi_agent: false
deploy_target: none
model_plan: orchestrator=fable-5-high; exec-complex=opus-fresh; exec-standard=sonnet-fresh; explore=sonnet-fresh
parallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=probe
---

## Goal

A concise paragraph describing this fixture's goal.

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
"""
def row(i):
    return "| T%d | 4 | build | Walk the table once. Rewrite the reader so it walks it once — row %05d | — | 30m | REQ-x | a.sh | — |\n" % (i, i)
def plan(path, size, suffix):
    body = head
    i = 0
    rows = {}
    while len(body.encode()) < size:
        i += 1
        rows[i] = len(body.encode())
        body += row(i)
    open(path, "w").write(body)
    total = len(body.encode())
    def nearest(off):
        return min(rows, key=lambda k: abs(rows[k] - off))
    for name, frac in (("a1", 0.122), ("a2", 0.912)):
        k = nearest(int(total * frac))
        old = row(k).rstrip("\n")
        new = old.replace("| build |", "| bogus |")
        put(name + suffix, {"session_id": sid, "tool_name": "Edit",
            "tool_input": {"file_path": path, "old_string": old, "new_string": new,
                           "replace_all": False}})
        meta[name + suffix] = rows[k]
    meta["plan" + suffix] = total
plan(plan_s, 65790, "")
plan(plan_l, LARGE, "-l")

def bash_payload(cwd, cmd, agent=False):
    p = {"session_id": sid, "cwd": cwd, "hook_event_name": "PreToolUse", "tool_name": "Bash",
         "tool_input": {"command": cmd}, "tool_use_id": "toolu_hook_timeout"}
    if agent:
        p["agent_id"] = actor
        p["agent_type"] = "bionic:test-runner"
    return p

# -- b: a python heredoc rewriting a plan through s.replace('''…''', '''…''') --
def heredoc(size):
    lines = ["python3 - <<'PY'", "p = '.bionic/docs/plans/active.md'", "s = open(p).read()"]
    n = 0
    while len("\n".join(lines)) < size:
        n += 1
        lines.append("s = s.replace('''| T%d | 4 | build | the \"old\" reader — pending |''', '''| T%d | 4 | build | the \"new\" reader — landed |''')" % (n, n))
    lines += ["open(p, 'w').write(s)", "PY"]
    return "\n".join(lines)

# -- c: single-quoted words, one obfuscated commit at the end --
def quoted(size):
    cmd = "printf '%s\\n'"
    k = 0
    while len(cmd) < size:
        k += 1
        cmd += " 'w%04d'" % k
    return cmd + " && g'i't commit -m x"

# -- d: three && segments; the first is em dashes ending in a redirect --
def dash_seg(n):
    return 'printf %s "' + ("—" * n) + '" > out.txt'

# -- e, f, g: a python3 -c body, never a heredoc, so nothing strips it before the classifier.
#    Many short lines, not a few long ones: cmd_class_lines's line loop cost lines × length.
def pybody(size, measure_bytes):
    b = ["import re", "p = \".bionic/docs/plans/active.md\"", "s = open(p).read()"]
    n = 0
    while (len("\n".join(b).encode()) if measure_bytes else len("\n".join(b))) < size:
        n += 1
        b.append("s = s.replace(\"T%d — a\", \"T%d — b\")" % (n, n))
    b.append("open(p, \"w\").write(s)")
    return "\n".join(b)

# -- k: many SHORT double-quoted runs, each holding a backslash, then `make`.
#    The quote-end scan paid per run on this shape; e/f are ONE long run. --
def kq(runs):
    return "echo " + " ".join(['"\\""'] * runs)

for suffix, hd_size, c_size, d_n, e_size, k_runs, g_size in (
        ("",   65400,  7680,  8000,  51700, 10400, 64000),
        ("-l", LARGE,  LARGE, 66700, LARGE, 40000, LARGE)):
    h = heredoc(hd_size)
    put("b2" + suffix, bash_payload(r_agent, h + "\ngit commit -m 'T4: rewrite'", agent=True))
    # b3, b4: b2's heredoc behind a leading cd, then a commit. b3's cd is relative, so only the
    # leading-cd read runs; b4's names an absolute directory, so the scan for later cds runs
    # too. The evidence gate's refusal of what Step 5 owes can only come after both.
    put("b3" + suffix, bash_payload(r_commit, "cd sub && " + h + "\ngit commit -m x"))
    put("b4" + suffix, bash_payload(r_commit, "cd " + r_commit + " && " + h + "\ngit commit -m x"))
    meta["b3" + suffix] = len("cd sub && " + h + "\ngit commit -m x")
    c = quoted(c_size)
    put("c" + suffix, bash_payload(r_commit, c))
    meta["c" + suffix] = len(c)
    meta["c_quotes" + suffix] = c.count("'")
    seg = dash_seg(d_n)
    put("d" + suffix, bash_payload(r_chain, seg + " && echo two && echo three"))
    # d2: the same long segment, then a build segment — the witness that d's silence is the
    # hook finishing its walk rather than leaving early.
    put("d2" + suffix, bash_payload(r_chain, seg + " && make && echo three"))
    meta["d_seg_chars" + suffix] = len(seg)
    body = pybody(e_size, False)
    sq = "python3 -c '" + body + "'"
    dq = "python3 -c \"" + body.replace("\"", "'") + "\""
    put("e" + suffix, bash_payload(r_chain, sq))
    # e2, f: `make` on the next line — a build deny can only come from the segment after it.
    put("e2" + suffix, bash_payload(r_chain, sq + "\nmake"))
    put("f" + suffix, bash_payload(r_chain, dq + "\nmake"))
    meta["e_bytes" + suffix] = len(sq.encode())
    meta["e_lines" + suffix] = body.count("\n") + 1
    meta["e_inner_quotes" + suffix] = body.count("'")
    k = kq(k_runs)
    put("k" + suffix, bash_payload(r_chain, k + "\nmake"))
    meta["k" + suffix] = len(k)
    # g, g2: run where the cwd holds `memory` and the command does not. g writes inside the
    # repo, so silence; g2 writes the store after the same body, and the memory wall's refusal
    # can only come from a tokenizer that walked past it.
    gbody = pybody(g_size, True)
    gq = "python3 -c '" + gbody + "'"
    put("g" + suffix, bash_payload(r_mem, gq + " > out.md"))
    put("g2" + suffix, bash_payload(r_mem, gq + " > ~/.claude/projects/-x/memory/n.md"))
    meta["g_bytes" + suffix] = len(gq.encode())
    meta["g_memory" + suffix] = (gq + " > out.md").count("memory")
    meta["g_inner_quotes" + suffix] = gbody.count("'")

# -- §3's reduced pairs: the shapes d, e and b4 at sizes whose traces stay small, because the
#    base hot lines print their whole remainder on every step of the walk they take --
for suffix, d_n, e_size, hd_size in (("-rs", 200, 2000, 2000), ("-rl", 800, 8000, 8000)):
    put("d" + suffix, bash_payload(r_chain, dash_seg(d_n) + " && echo two && echo three"))
    put("e" + suffix, bash_payload(r_chain, "python3 -c '" + pybody(e_size, False) + "'"))
    put("b4" + suffix, bash_payload(r_commit, "cd " + r_commit + " && " + heredoc(hd_size) + "\ngit commit -m x"))

# -- §3c's pair: the carrier reads a question of at most 65 536 bytes and refuses a larger one
#    unread ("command too large to read", hooks/permission-answer.sh), so its pair is 16 KB and
#    the largest question it reads, each a body with a credential read from the host on the next line, a reserved act
#    the table of acts leaves to this hook --
for name, size in (("pa", 16000), ("pa-l", 65400)):
    q = "python3 -c '" + pybody(size, True) + "'\ngh auth token"
    put(name, {"session_id": sid, "cwd": r_chain, "hook_event_name": "PermissionRequest",
               "tool_name": "Bash", "tool_input": {"command": q},
               "permission_mode": "bypassPermissions", "permission_suggestions": []})
    meta[name] = len(q.encode())

json.dump(meta, open(d + "/meta.json", "w"))
PY

meta() { jq -r ".[\"$1\"]" "$SANDBOX/in/meta.json"; }
expect_true "fixture: a1's old_string sits within 1 KB of offset 8000" \
  awk -v o="$(meta a1)" 'BEGIN { exit !(o > 7000 && o < 9000) }'
expect_true "fixture: a2's old_string sits within 1 KB of offset 60000" \
  awk -v o="$(meta a2)" 'BEGIN { exit !(o > 59000 && o < 61000) }'
expect_true "fixture: a1-l and a2-l sit at the same fractions of the large plan (12%, 91%)" \
  awk -v a="$(meta a1-l)" -v b="$(meta a2-l)" -v n="$(meta plan-l)" \
  'BEGIN { exit !(a > 0.11 * n && a < 0.13 * n && b > 0.90 * n && b < 0.92 * n) }'
expect_true "fixture: b3's command is at least 64 000 characters" test "$(meta b3)" -ge 64000
expect_true "fixture: c's command is ~7.7 K with over 1 500 single quotes" \
  awk -v n="$(meta c)" -v q="$(meta c_quotes)" 'BEGIN { exit !(n >= 7600 && n <= 7900 && q >= 1500) }'
expect_true "fixture: d's long segment is at least 8 000 characters" test "$(meta d_seg_chars)" -ge 8000
expect_true "fixture: e's command is at least 50 000 bytes" test "$(meta e_bytes)" -ge 50000
expect_true "fixture: e's body is at least 1 000 lines" test "$(meta e_lines)" -ge 1000
expect_eq "fixture: e's body holds no single quote, so it is one quoted word" "0" "$(meta e_inner_quotes)"
expect_true "fixture: b3's command is at least 64 000 characters" test "$(meta b3)" -ge 64000
expect_true "fixture: k's command is at least 52 000 characters" test "$(meta k)" -ge 52000
expect_true "fixture: g's small command is at least 64 000 bytes" test "$(meta g_bytes)" -ge 64000
for _m in b3-l c-l k-l; do
  expect_true "fixture: $_m's command is at least 200 000 characters" test "$(meta "$_m")" -ge 200000
done
expect_true "fixture: c-l keeps c's quote density (over one quote in six characters)" \
  awk -v n="$(meta c-l)" -v q="$(meta c_quotes-l)" 'BEGIN { exit !(q * 6 > n) }'
expect_true "fixture: e-l's command is at least 200 000 bytes, at least 3 000 lines" \
  awk -v n="$(meta e_bytes-l)" -v l="$(meta e_lines-l)" 'BEGIN { exit !(n >= 200000 && l >= 3000) }'
expect_true "fixture: g-l's command is at least 200 000 bytes" test "$(meta g_bytes-l)" -ge 200000
for _m in "" -l; do
  expect_eq "fixture: e$_m's body holds no single quote, so it is one quoted word" "0" "$(meta "e_inner_quotes$_m")"
  expect_eq "fixture: g$_m's body holds no single quote, so it is one quoted word" "0" "$(meta "g_inner_quotes$_m")"
  expect_eq "fixture: g$_m's command never says memory — the cwd is what screens it in" "0" "$(meta "g_memory$_m")"
done
expect_contains "fixture: …and g's cwd does" "memory" "$(jq -r .cwd "$SANDBOX/in/g.json")"


# pair <label> <shell> <script> <cwd> <small stdin> <large stdin> <want rc> <witness> <chan>: one traced run at each
# size; a witness of SILENT asserts empty stdout. PAIR_NS / PAIR_NL hold the counts row compares.
PAIR_NS=""; PAIR_NL=""
pair() {
  local label="$1" sh="$2" script="$3" cwd="$4" small="$5" large="$6" want_rc="$7" witness="$8" chan="$9"
  local size inp got n_s="" n_l=""
  ht_warm "$sh" "$script" "$small" "$cwd"
  for size in small large; do
    if [ "$size" = small ]; then inp="$small"; else inp="$large"; fi
    rm -f "$cwd/.bionic/tmp/farm-out.state"
    ht_count "$sh" "$script" "$inp" "$cwd"
    expect_eq "$label, $size: exit $want_rc" "$want_rc" "$HT_RC"
    if [ "$chan" = out ]; then got="$HT_OUT"; else got="$HT_ERR"; fi
    if [ "$witness" = SILENT ]; then
      expect_eq "$label, $size: the hot path was reached and answered — silence, with its pair beside it" "" "$got"
    else
      expect_contains "$label, $size: the hot path was reached — $witness" "$witness" "$got"
    fi
    if [ "$size" = small ]; then n_s="$HT_N"; else n_l="$HT_N"; fi
  done
  PAIR_NS="$n_s"; PAIR_NL="$n_l"
  echo "hook-timeout: $label: $n_s commands at $(ht_bytes "$small") bytes, $n_l at $(ht_bytes "$large") bytes"
  expect_true "$label: the tracer counted the run (${n_s:-0} commands)" test "${n_s:-0}" -gt 0
}
row() {
  local id="$1" hook="$2" repo="$3" want_rc="$4" witness="$5" chan="$6" sh
  for sh in $SHELLS; do
    pair "$id [$sh]" "$sh" "$hook" "$repo" "$SANDBOX/in/$id.json" "$SANDBOX/in/$id-l.json" "$want_rc" "$witness" "$chan"
    expect_eq "$id [$sh]: the hook runs as many commands on the large input as on the small one" "$PAIR_NS" "$PAIR_NL"
  done
}

# A seam first on PATH (awk; cat in HT_ONE; bash in HT_PROBE) holds each call, or each
# matching HT_ARGS, while the deadline is armed until it fires or 2 s pass; a `sleep` first on PATH marks the deadline's
# sleeper (operand BIONIC_DEADLINE_S) armed, then fired.
HT_SLOW="$SANDBOX/slow"; HT_ONE="$SANDBOX/one"; HT_PROBE="$SANDBOX/probe"; mkdir -p "$HT_SLOW" "$HT_ONE" "$HT_PROBE"
for p in "$HT_SLOW/awk" "$HT_ONE/cat" "$HT_PROBE/bash"; do
  printf '#!/bin/bash\nn=0\nif [ -e "%s/armed" ] && [[ "$*" == ${HT_ARGS:-*} ]]; then until [ -e "%s/fired" ] || [ "$n" -ge 40 ]; do /bin/sleep 0.05; n=$((n + 1)); done; fi\nexec %s "$@"\n' \
    "$HT_SLOW" "$HT_SLOW" "$(command -v "${p##*/}")" > "$p"
done
printf '#!/bin/bash\n[ "$1" != "${BIONIC_DEADLINE_S:-}" ] || : > "%s/armed"\n/bin/sleep "$@"; rc=$?\n[ "$1" != "${BIONIC_DEADLINE_S:-}" ] || : > "%s/fired"\nexit $rc\n' \
  "$HT_SLOW" "$HT_SLOW" > "$HT_SLOW/sleep"
chmod +x "$HT_SLOW/awk" "$HT_SLOW/sleep" "$HT_ONE/cat" "$HT_PROBE/bash"; ln -s "$HT_SLOW/sleep" "$HT_ONE/sleep"; ln -s "$HT_SLOW/sleep" "$HT_PROBE/sleep"
ht_late() {  # <hook> <stdin-file> <cwd> [slow|<seam dir>] -> HT_RC, HT_OUT, HT_ERR; a seam runs it with a 1 s deadline
  local seam="${4:-}"
  [ "$seam" != slow ] || { seam="$HT_SLOW"; rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"; }
  if [ -n "$seam" ]; then PATH="$seam:$PATH" BIONIC_DEADLINE_S=1 ht_run /bin/bash "$1" "$2" "$3"; else ht_run /bin/bash "$1" "$2" "$3"; fi
}
ht_fired() { [ ! -e "$HT_SLOW/fired" ] || printf fired; }
R_DLW="$(mk_repo dl-wall)"
jq -nc --arg s "$SID" --arg d "$R_DLW" '{session_id:$s,cwd:$d,hook_event_name:"PreToolUse",tool_name:"Bash",
  tool_input:{command:"git commit -m x"}}' > "$SANDBOX/in/dl-wall.json"
dl_late_out() {
  [ "$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.permissionDecision // ""' 2>/dev/null)" = deny ] || printf 'no deny on stdout'
}
dl_until() {  # <shell test> -> 0 once it holds, 1 after 10 s: a poll that ends on its event
  local n=0
  until eval "$1"; do [ "$n" -lt 200 ] || return 1; /bin/sleep 0.05; n=$((n + 1)); done
}

section "1 — governing-skill: a 64 KB / 200 KB plan Edit near its start and near its end"
echo "hook-timeout: shells = $SHELLS"
row a1 "$GS_HOOK" "$R_GS" 2 "kind bogus" err
row a2 "$GS_HOOK" "$R_GS" 2 "kind bogus" err

section "2 — bash-walls: the heredoc, the quote-dense command, the long chain segment"
row b2 "$WALLS_HOOK" "$R_AGENT"  2 "a read-only role never commits" err
row c  "$WALLS_HOOK" "$R_COMMIT" 2 "a fact this step owes is missing" err
# d2 adds a build segment behind d's long one, so its deny proves the walk got past it.
row d  "$WALLS_HOOK" "$R_CHAIN"  0 SILENT out
row d2 "$WALLS_HOOK" "$R_CHAIN"  0 "chain-class command" out

section "2b — bash-walls: a quoted python3 -c body the classifier reads whole (T22)"
# e2 and f put `make` after e's body, so their deny proves the reading walked past it.
row e  "$WALLS_HOOK" "$R_CHAIN"  0 SILENT out
row e2 "$WALLS_HOOK" "$R_CHAIN"  0 "farm-out [deny] class=build" err
row f  "$WALLS_HOOK" "$R_CHAIN"  0 "farm-out [deny] class=build" err
row k  "$WALLS_HOOK" "$R_CHAIN"  0 "farm-out [deny] class=build" err

section "2c — bash-walls: a leading cd before the heredoc, and a body read for its writes (T28)"
# b3 and b4 are b behind a `cd`; the refusal is the evidence gate judging the commit after reading where the `cd` went.
row b3 "$WALLS_HOOK" "$R_COMMIT" 2 "a fact this step owes is missing" err
row b4 "$WALLS_HOOK" "$R_COMMIT" 2 "a fact this step owes is missing" err
# g is counted (it writes out.md, silence); g2 writes the store after the same body, so its refusal proves the whole read.
export BIONIC_CLAUDE_HOME="$FAKE_HOME/.claude"
row g  "$WALLS_HOOK" "$R_MEM"    0 SILENT out
row g2 "$WALLS_HOOK" "$R_MEM"    2 "this writes the memory store" err
unset BIONIC_CLAUDE_HOME

section "3c — permission-answer: a 16 KB and a 64 KB question answered in as many commands (wave-25 T4, D1)"
# The carrier is registered at timeout 10 and a hook killed mid-read answers nothing, so it is counted whole under 3.2 on
# e's body with an issue opened on the next line. The large question is the largest it reads (past 65 536 bytes it denies
# unread, a different path); the witness is the reserved denial.
PA_HOOK="${BIONIC_HOOKS_DIR}/permission-answer.sh"
jq '.tool_input.command = "touch out.txt"' "$SANDBOX/in/pa.json" > "$SANDBOX/in/pa-small.json"
expect_true "fixture: the carrier's small question is at least 16 000 bytes" test "$(meta pa)" -ge 16000
expect_true "fixture: …and the large one between 64 000 and the 65 536 it reads" \
  awk -v n="$(meta pa-l)" 'BEGIN { exit !(n >= 64000 && n <= 65536) }'
expect_eq "fixture: /bin/bash is 3.2, the shell the CLI runs the hook under" "1" "$OLD_IS_32"
ht_run /bin/bash "$PA_HOOK" "$SANDBOX/in/pa-small.json" "$R_CHAIN"
expect_eq "permission-answer small [/bin/bash]: answered (denied: this unbound session's payload names no scratch)" \
  "deny" "$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.decision.behavior // "none"' 2>/dev/null)"
PA_NS=""; PA_NL=""
ht_warm /bin/bash "$PA_HOOK" "$SANDBOX/in/pa.json" "$R_CHAIN"
for _sz in "" -l; do
  ht_count /bin/bash "$PA_HOOK" "$SANDBOX/in/pa$_sz.json" "$R_CHAIN"
  expect_eq "permission-answer pa$_sz [/bin/bash]: exit 0" "0" "$HT_RC"
  expect_contains "permission-answer pa$_sz: the reading got past the body to the credential read — a reserved denial" \
    "touches credentials" "$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.decision.message // ""' 2>/dev/null)"
  if [ -z "$_sz" ]; then PA_NS="$HT_N"; else PA_NL="$HT_N"; fi
done
echo "hook-timeout: permission-answer under /bin/bash ($(ht_version /bin/bash)): $PA_NS commands at $(meta pa) bytes, $PA_NL at $(meta pa-l)"
expect_true "permission-answer [/bin/bash]: the tracer counted the carrier (${PA_NS:-0} commands)" test "${PA_NS:-0}" -gt 0
expect_eq "permission-answer [/bin/bash]: the carrier answers in as many commands at 64 KB as at 16 KB" "$PA_NS" "$PA_NL"

section "DEADLINE — a wall slowed past its own deadline answers before the platform's limit and says to run again"
# fails-when: the deadline is cut from hooks/bash-walls.sh or hooks/canonical-sdlc-governing-skill.sh, so that wall,
# slowed past a 1 s BIONIC_DEADLINE_S, admits the call (DL-1); the payload is refused when judged in time, so DL-1's
# refusal proves nothing (DL-0). The commit wall answers late, the guard refuses.
R_DLG="$(mk_repo dl-guard)"
DL_PLAN_SRC="$(plan_fixture --current 3 "$SANDBOX/dl-plan/plans/epic-01-demo/wave-02-g.plan.md" task)"
jq -nc --arg s "$SID" --arg d "$R_DLG" --rawfile c "$DL_PLAN_SRC" '{session_id:$s,cwd:$d,hook_event_name:"PreToolUse",
  tool_name:"Write",tool_input:{file_path:"\($d)/.bionic/docs/plans/epic-01-demo/wave-02-g.plan.md",content:$c}}' > "$SANDBOX/in/dl-guard.json"
dl_said() {  # <hook> -> 0 when the slowed hook answered as its kind does: the commit wall late, the guard refused
  case "$1" in
    bash-walls.sh) [ "$HT_RC" = 0 ] && [ -z "$(dl_late_out)" ] ;;
    *) [ "$HT_RC" = 2 ] ;;
  esac
}
while read -r dl_key dl_hook dl_repo; do
  ht_late "$BIONIC_HOOKS_DIR/$dl_hook" "$SANDBOX/in/dl-$dl_key.json" "$dl_repo"
  expect_eq "DL-0 $dl_hook, judged in time: the call passes" "0" "$HT_RC"
  [ "$HT_RC" = 0 ] || echo "DL-0 $dl_hook said: $(printf '%.300s' "$HT_ERR")"
  ht_late "$BIONIC_HOOKS_DIR/$dl_hook" "$SANDBOX/in/dl-$dl_key.json" "$dl_repo" slow
  expect_true "DL-1 $dl_hook, slowed past its 1 s deadline: answered as its kind (exit $HT_RC)" dl_said "$dl_hook"
  expect_contains "DL-1 …it says it ran out of time" "ran out of time" "$HT_ERR"
  expect_contains "DL-1 …and to do it again" "again" "$HT_ERR"
  expect_eq "DL-1 …at its deadline, which fired while its work was held" "fired" "$(ht_fired)"
done <<DL_EOF
wall bash-walls.sh $R_DLW
guard canonical-sdlc-governing-skill.sh $R_DLG
DL_EOF
# fails-when: the arm ignores who wrote the input, so the close's own ask, slowed past its deadline, is cut (DL-2);
# the arm skips any id that starts like the close's, so a near form is not cut (DL-3).
for dl_id in closeout-preflight-41-7-2 closeout-preflight-41-7-2x; do
  jq -c --arg i "$dl_id" '.session_id = $i' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-close.json"
  ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-close.json" "$R_DLW" slow
  case "$dl_id" in
    *x) expect_true "DL-3 an id near the close's form ($dl_id), slowed: cut late, as a host call" dl_said bash-walls.sh ;;
    *) expect_eq "DL-2 the close's own ask ($dl_id), slowed past its 1 s deadline: no host cuts it, judged in full" "0" "$HT_RC"
       expect_eq "DL-2 …and never cut late" "no deny on stdout" "$(dl_late_out)" ;;
  esac
done
# fails-when: the arm trusts a sc_deadline the environment exported instead of the library's own, so the deadline is the
# function's 1 s, not the registration's 57 s lowered to 2 (DL-4).
DL_EX="$(sc_deadline() { SC_S=1; }; export -f sc_deadline; rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"
  PATH="$HT_SLOW:$PATH" BIONIC_DEADLINE_S=2 ht_run /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-wall.json" "$R_DLW"
  printf '%s|%s|%s' "$HT_RC" "$(dl_late_out)" "$HT_ERR")"
expect_eq "DL-4 a sc_deadline the environment exports is not read: the slowed wall is cut late (exit 0, a deny)" "0|" \
  "$(printf '%s\n' "$DL_EX" | head -1 | cut -d'|' -f1,2)"
expect_contains "DL-4 …at the registration's deadline, lowered to 2 s, not the function's 1 s" "this command 2 s after" "$DL_EX"

# fails-when: the body runs in the foreground, so the deadline waits for a held child and the answer comes once the
# child has run out (DL-5); the late answer takes a refusal's exit and line, so no suite can tell it from a failed gate (DL-6).
# The seam holds the body's first awk as a 30 s holder, which only the wall's end of its group kills; left alone it writes `ran out`.
R_DLL="$(mk_repo dl-late)"; DL_PLAN="$R_DLL/.bionic/docs/plans/epic-01-demo/wave-01-l.plan.md"
bound_marker "$R_DLL" "$SID" "$(plan_fixture --current 5 "$DL_PLAN" wave)"
jq -c --arg d "$R_DLL" '.cwd = $d' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-late.json"
jq -c '.tool_input.command = "git push origin HEAD:main"' "$SANDBOX/in/dl-late.json" > "$SANDBOX/in/dl-push.json"
HT_HOLD="$SANDBOX/hold"; mkdir -p "$HT_HOLD"; DL_HOLDER="ht-holder-${SANDBOX##*.}"
printf '#!/bin/bash\n[ -e "%s/started" ] && exec %s "$@"\nprintf "%%s\\n" "${BIONIC_HELD:-none}" > "%s/started"\n(exec -a %s /bin/sleep 30)\necho ran out >> "%s/started"\n' \
  "$HT_HOLD" "$(command -v awk)" "$HT_HOLD" "$DL_HOLDER" "$HT_HOLD" > "$HT_HOLD/awk"; chmod +x "$HT_HOLD/awk"
dl_hands() { /usr/bin/grep -h '|ev=hand|what=wall-late|' "$(run_log "$DL_PLAN")" 2>/dev/null; }
ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-late.json" "$R_DLL" "$HT_HOLD"
expect_regex "DL-5 a commit wall with one child held past its 1 s deadline answered before the child ran out" '^1$' "$(/usr/bin/grep -c . "$HT_HOLD/started")"
expect_eq "DL-5 …and blocked the call: a PreToolUse deny on stdout" "" "$(dl_late_out)"
expect_true "DL-5 …and the held child is gone: the wall ended its group" dl_until '! pgrep -f "$DL_HOLDER" >/dev/null'
DL_HELD="$(head -1 "$HT_HOLD/started" 2>/dev/null)"
expect_match "DL-5 …the child was held inside the body's hold" "*/bionic-held-*" "$DL_HELD"
expect_true "DL-5 …which the late wall removed" dl_until '[ ! -e "$DL_HELD" ]'
pkill -f "$DL_HOLDER" 2>/dev/null || :
dl_until '[ -n "$(dl_hands)" ]'
expect_eq "DL-6 the late wall wrote one hand line, what=wall-late" "1" "$(dl_hands | /usr/bin/grep -c .)"
expect_late "DL-6 the late wall reads as late: exit 0, no refusal's line, a late hand line" "$HT_RC" "$HT_ERR" "$(dl_hands)"
expect_contains "DL-6 …its own line on stderr" "bionic: command late — the wall ran out of time" "$HT_ERR"
ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-push.json" "$R_DLL"
expect_eq "DL-6 a refusal by the same wall, judged in time: exit 2" "2" "$HT_RC"
expect_contains "DL-6 …which expect_late reads as no late hook" "exit 2, not 0" "$(_tf_late_why "$HT_RC" "$HT_ERR" "$(dl_hands)")"

# fails-when: the third refusal in a row says what the first two say, so it names neither the doctor nor the verb that
# declares a hand act (DL-3RD); every refusal reads the count as two, so the first names them too; the count is not kept,
# so the third does not; a commit judged in time leaves the count standing, so the late one after it names them.
R_D3="$(mk_repo dl-third)"
jq -c --arg d "$R_D3" '.cwd = $d' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-3rd.json"
DL3_F="$R_D3/.bionic/tmp/wall-late-$SID.state"
dl3_late() {  # <n> -> one slowed commit, then its count once the recorder has written it
  ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-3rd.json" "$R_D3" slow
  dl_until '[ "$(cat "$DL3_F" 2>/dev/null)" = "n='"$1"'" ]'
}
for n in 1 2 3; do
  dl3_late "$n"
  expect_contains "DL-3RD late commit $n: the count is n=$n" "n=$n" "$(cat "$DL3_F" 2>/dev/null)"
  expect_contains "DL-3RD …refused for time" "ran out of time" "$HT_ERR"
  if [ "$n" -lt 3 ]; then
    expect_absent "DL-3RD …no mention of /bionic:doctor before the third" "/bionic:doctor" "$HT_ERR"
    expect_absent "DL-3RD …nor of the bypass verb" "session-poker.sh bypass" "$HT_ERR"
  else
    expect_contains "DL-3RD …the third names the doctor" "This is the third refusal for time in a row. Run /bionic:doctor" "$HT_ERR"
    expect_contains "DL-3RD …and the verb that declares a hand act" "session-poker.sh bypass '<what was done>' --why '<reason>'" "$HT_ERR"
  fi
done
ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-3rd.json" "$R_D3"
expect_eq "DL-3RD a commit judged in time: it passes" "0" "$HT_RC"
expect_true "DL-3RD …and the count is emptied" test ! -s "$DL3_F"
dl3_late 1
expect_contains "DL-3RD the late commit after it is the first again" "ran out of time" "$HT_ERR"
expect_absent "DL-3RD …naming no doctor" "/bionic:doctor" "$HT_ERR"
expect_absent "DL-3RD …and no bypass verb" "session-poker.sh bypass" "$HT_ERR"

# fails-when: hooks.json gives the commit wall a deadline at or under the 11 s its body takes on a long run's plan
# and log, so every commit there is cut late (DL-ROOM). No clock is read. A `sleep` first on PATH, handed the
# deadline, says whether a 12 s body ends before it: it lasts until the wall ends it when the body does, and ends,
# firing the deadline, once the body is held when it does not. An awk first on PATH holds the body while it does not.
# The control is the same body under the 11 s BIONIC_DEADLINE_S lowers its deadline to.
HT_ROOM="$SANDBOX/room"; mkdir -p "$HT_ROOM"
cat > "$HT_ROOM/sleep" <<ROOM_SLEEP
#!/bin/bash
case "\$1" in ''|*[!0-9]*|0|1) exec /bin/sleep "\$@" ;; esac
[ "\$1" -le 12 ] || : > "$HT_ROOM/room"
printf '%s\n' "\$1" > "$HT_ROOM/armed-at"
cut() { [ -e "$HT_ROOM/held" ] && [ ! -e "$HT_ROOM/room" ]; }
n=0; until cut || [ "\$n" -ge 600 ]; do /bin/sleep 0.05; n=\$((n + 1)); done
cut
ROOM_SLEEP
cat > "$HT_ROOM/awk" <<ROOM_AWK
#!/bin/bash
n=0
if [ -e "$HT_ROOM/armed-at" ] && [ ! -e "$HT_ROOM/room" ]; then
  : > "$HT_ROOM/held"; until [ "\$n" -ge 600 ]; do /bin/sleep 0.05; n=\$((n + 1)); done
fi
exec $(command -v awk) "\$@"
ROOM_AWK
chmod +x "$HT_ROOM/sleep" "$HT_ROOM/awk"
R_DLRM="$(mk_repo dl-room)"; DR_PLAN="$R_DLRM/.bionic/docs/plans/epic-01-demo/wave-01-r.plan.md"
bound_marker "$R_DLRM" "$SID" "$(plan_fixture --current 5 "$DR_PLAN" wave)"
jq -c --arg d "$R_DLRM" '.cwd = $d' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-room.json"
DR_AT=""
dr_run() {  # [<BIONIC_DEADLINE_S>] -> the Step 5 commit, its body 12 s on the seam's clock: HT_RC, HT_OUT, HT_ERR; DR_AT, the deadline armed
  rm -f "$HT_ROOM/room" "$HT_ROOM/armed-at" "$HT_ROOM/held"
  PATH="$HT_ROOM:$PATH" ht_run /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-room.json" "$R_DLRM" BIONIC_DEADLINE_S="${1:-}"
  DR_AT="$(cat "$HT_ROOM/armed-at" 2>/dev/null)"
}
dr_run
expect_eq "DL-ROOM a commit whose body takes 12 s is judged under the shipped limit: the gate's refusal, exit 2" "2" "$HT_RC"
expect_contains "DL-ROOM …for the fact its step owes" "a fact this step owes is missing" "$HT_ERR"
expect_absent "DL-ROOM …and not for time" "ran out of time" "$HT_ERR"
dr_run 11
expect_eq "DL-ROOM the same body under an 11 s deadline is cut late: exit 0, a deny on stdout, 11 s armed" "0||11" "$HT_RC|$(dl_late_out)|$DR_AT"
expect_contains "DL-ROOM …and it says it ran out of time" "ran out of time" "$HT_ERR"
expect_true "DL-ROOM …and the late wall's recorder wrote its hand line" dl_until '/usr/bin/grep -qs "|what=wall-late|" "$(run_log "$DR_PLAN")"'
section "LIMIT — a hook's deadline is the limit hooks.json registers for it, less the margin, and is stated nowhere else"
# fails-when: a hook's registration is not found or is read as another's, so it has no deadline or a wrong one (LM-1); a limit is
# kept in a second place, so a registration changed alone moves no deadline (LM-2); of two registrations of one hook the
# greater is taken, so the host ends the other unjudged (LM-3); a hook the file gives no limit is given one (LM-4).
LM_P="$SANDBOX/lm"; mkdir -p "$LM_P/scripts/lib" "$LM_P/hooks"; cp "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh" "$LM_P/scripts/lib/"
lm_read() { /bin/bash -c '. "$1"; for w in $SC_HOOK_FILE; do sc_deadline "${w%%=*}" || SC_S=none; echo "${w%%=*}=$SC_S"; done' _ "$LM_P/scripts/lib/ceilings.sh" | xargs; }  # -> <key>=<deadline> for each hook of the table
lm_of() { lm_read | tr ' ' '\n' | /usr/bin/grep "^$1="; }
cp "$BIONIC_HOOKS_DIR/hooks.json" "$LM_P/hooks/"
LM_W="$(/bin/bash -c '. "$1"; echo "$SC_HOOK_FILE"' _ "$LM_P/scripts/lib/ceilings.sh" | tr ' ' '\n' | while IFS='=' read -r k f; do
  echo "$k=$(( $(jq -r --arg f "/hooks/$f.sh" '[.hooks[][].hooks[] | select(.command | split(" ")[0] | endswith($f)) | .timeout] | min' "$BIONIC_HOOKS_DIR/hooks.json") - 3 ))"; done | xargs)"
expect_regex "LM-1 meta: jq reads the wall's registration, 60 s, and every other's" '^wall=57 stop=7 dispatch=22 .*session-start=7$' "$LM_W"
expect_eq "LM-1 each hook's deadline is its registration less the margin, as jq reads the file" "$LM_W" "$(lm_read)"
lm_set() { jq "$1" "$BIONIC_HOOKS_DIR/hooks.json" > "$LM_P/hooks/hooks.json"; }  # <jq edit>
lm_set '(.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[0].timeout) = 41'
expect_eq "LM-2 the wall's registration changed alone moves its deadline" "wall=38" "$(lm_of wall)"
lm_set '(.hooks.PostToolUse[] | select(.matcher == "Write|Edit") | .hooks[0].timeout) = 8'
expect_eq "LM-3 of the guard's two registrations the lesser is its deadline" "guard=5" "$(lm_of guard)"
lm_set 'del(.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[0].timeout)'
expect_eq "LM-4 a wall registered with no limit has no deadline, and takes none from the next hook" "wall=none stop=7" "$(lm_of wall) $(lm_of stop)"

section "LATE-WORDS — a late refusal says what took the time, and guesses nothing about the machine"
# fails-when: a late wall names no read, or blames the load (LW-1); the read it was in, or the longest it had finished, is the wrong
# one or has the wrong seconds (LW-2), or a wall that named no read says something of one (LW-3); the guard's or the dispatch
# wall's words blame the load (LW-4, LW-5).
ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-wall.json" "$R_DLW" slow
LW="$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason' 2>/dev/null)"
expect_regex "LW-1 the deny names the read the wall was in when time ran out, with its seconds" "When time ran out it was in [a-z' ]+, for [0-9]+ s\\." "$LW"
expect_contains "LW-1 …and says to run it again" "Fix: run the command again." "$LW"
expect_absent "LW-1 …and blames no load" "overloaded" "$LW"
lw_words() {  # <steps> -> the words of a wall late at its 57th second
  /bin/bash -c '. "$1/context.sh"; _BIONIC_DEADLINE_STEPS="$2"; SECONDS=57; _bionic_deadline_words command command again; printf %s "$_BIONIC_DEADLINE_ERR"' _ \
    "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1"
}
expect_contains "LW-2 the read it was in, then the longest finished, each with its seconds" \
  "When time ran out it was in d, for 9 s. The longest read it had finished: b, 41 s." "$(lw_words $'0 a\n3 b\n44 c\n48 d\n')"
expect_contains "LW-2 …and the first read alone, when none had finished" "it was in a, for 57 s."$'\n\n'"Fix: again." "$(lw_words $'0 a\n')"
LW="$(lw_words "")"
expect_contains "LW-3 a wall that names no read still says how it ended" "Nothing was done."$'\n\n'"Fix: again." "$LW"
expect_absent "LW-3 …and nothing of a read" "When time ran out" "$LW"
ht_late "$BIONIC_HOOKS_DIR/canonical-sdlc-governing-skill.sh" "$SANDBOX/in/dl-guard.json" "$R_DLG" slow
expect_contains "LW-4 the guard, late, says to write it again" "Fix: write it again." "$HT_ERR"
expect_absent "LW-4 …and blames no load" "overloaded" "$HT_ERR"
LW="$(/bin/bash -c '. "$1/dispatch.sh"; dispatch_say deadline 22 ""; printf %s "$DISPATCH_DETAIL"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib")"
expect_contains "LW-5 the dispatch wall, late, says to dispatch again" "Fix: dispatch again. If it recurs, run /bionic:doctor." "$LW"
expect_absent "LW-5 …and blames no load" "overloaded" "$LW"

section "JOBWARN — the shell's job-control warning never joins a hook's message"
# fails-when: either start in context.sh's deadline wrapper turns job control on bare, so the warning the shell prints
# under load (`child setpgid … Operation not permitted`) reaches the hook's stderr, in front of a pass's silence (JW-1)
# or a late refusal's words (JW-2, which also starts the late recorder), or a bare `set -m` stands in the file (JW-3).
# A `set` function loaded through BASH_ENV prints the warning wherever `set -m` runs, as a loaded machine does at the
# fork; JW-0 proves it prints, and the sleeper seam proves the deadline was armed, so a silence is not an unarmed wall.
JW_SHIM="$SANDBOX/jw-set.sh"
printf 'set() { case "${1:-}" in -m) echo "child setpgid (1 to 2): Operation not permitted" >&2 ;; esac; builtin set "$@"; }\n' > "$JW_SHIM"
JW_SEAM="$SANDBOX/jw-seam"; mkdir -p "$JW_SEAM"; ln -s "$HT_SLOW/sleep" "$JW_SEAM/sleep"
expect_contains "JW-0 the shim prints the warning where a bare set -m runs" "child setpgid" \
  "$(BASH_ENV="$JW_SHIM" /bin/bash -c 'set -m; set +m' 2>&1)"
rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"
JW_PASS="$(PATH="$JW_SEAM:$PATH" BASH_ENV="$JW_SHIM" BIONIC_DEADLINE_S=5 ht_run /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-wall.json" "$R_DLW"
  printf '%s|%s' "$HT_RC" "$HT_ERR")"
expect_true "JW-1 the wall's deadline was armed for the call" test -e "$HT_SLOW/armed"
expect_eq "JW-1 a call judged in time passes, and its stderr holds no warning" "0|" "$JW_PASS"
rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"
PATH="$HT_SLOW:$PATH" BASH_ENV="$JW_SHIM" BIONIC_DEADLINE_S=1 ht_run /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-wall.json" "$R_DLW"
expect_contains "JW-2 a call slowed past its deadline is refused late, in the wall's own words" "ran out of time" "$HT_ERR"
expect_absent "JW-2 …and no warning joins them" "child setpgid" "$HT_ERR"
JW_BARE="$(/usr/bin/grep -nE '^[[:space:]]*(set -m|.*[;&|(][[:space:]]*set -m)' "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/context.sh" || true)"
expect_empty "JW-3 context.sh turns job control on nowhere" "$JW_BARE"
expect_true "JW-3 …while lib/suite.sh, the one helper, does" /usr/bin/grep -q 'set -m' "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/suite.sh"

section "ONE-ANSWER — a wall whose deadline passes after it printed an answer prints one answer"
# fails-when: the late deny follows the fold's: two documents on stdout. The deletion makes the build one a late wall refuses.
jq -c '.tool_input.command = "make && rm -f out.txt"' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-make.json"
rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"
HT_ARGS='*/bionic-fold.*' ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-make.json" "$R_DLW" "$HT_ONE"
expect_eq "ONE-1 a deny held past its 1 s deadline once printed: the deadline fired, one document on stdout, exit 0" \
  "fired|1|0" "$([ ! -e "$HT_SLOW/fired" ] || echo fired)|$(printf '%s' "$HT_OUT" | jq -s length)|$HT_RC"

section "TURN-END — a turn end past its deadline ends every time, silent, its stop event saying late and no refusal's line written"
# fails-when: the every-other counter is put back, so a late end is refused; it writes a refusal's line, or no stop event, or
# its deadline is not armed, so a slowed end is not late; the end prints anything, or its event names no check.
R_TE="$(mk_repo turn-end)"; TE_PLAN="$R_TE/.bionic/docs/plans/epic-01-demo/wave-01-t.plan.md"
bound_marker "$R_TE" "$SID" "$(plan_fixture --current 5 "$TE_PLAN" wave)"
jq -nc --arg s "$SID" --arg d "$R_TE" '{session_id:$s,cwd:$d,hook_event_name:"Stop",stop_hook_active:false}' > "$SANDBOX/in/te.json"
te_ends() { /usr/bin/grep -hE '[|]ev=(begin|stop|hand)[|]' "$(run_log "$TE_PLAN")" 2>/dev/null | sed -E 's/^run\/v1\|ev=([a-z]*)\|.*/\1/' | xargs; }
te_late() { /usr/bin/grep -h '|ev=stop|' "$(run_log "$TE_PLAN")" 2>/dev/null | tail -1 | /usr/bin/grep -oE '\|late=[a-z_]+\|' | tr -d '|'; }
te_stop() { rm -f "$HT_SLOW/fired"; ht_late "$BIONIC_HOOKS_DIR/stop.sh" "$SANDBOX/in/te.json" "$R_TE" "$@"; }
te_want=""
for n in 1 2 3; do
  te_stop slow; te_want="${te_want:+$te_want }begin stop"
  expect_eq "TE-$n slow end $n in a row: exit 0, silent on both streams, a begin and a stop more and no hand line" "0|||$te_want" \
    "$HT_RC|$HT_OUT|$HT_ERR|$(te_ends)"
  te_d="$(te_late)"; te_d="${te_d#late=}"
  expect_nonempty "TE-$n …the stop event names the check the deadline stopped" "$te_d"
  expect_eq "TE-$n …at its deadline, which fired while its work was held" "fired" "$(ht_fired)"
done
te_stop
expect_eq "TE-4 a turn end judged in time passes, silent, and its stop event is not late" "0|$te_want begin stop||" "$HT_RC|$(te_ends)|$(te_late)|$HT_OUT"

section "KEPT-WHOLE — a kept answer comes back whole, and a label is built only when counted"
# fails-when: lib/proof.sh `_proof_derive_got` drops a last line break or part of a character, to either reader (KC-1);
# `_proof_derive` builds its counter's label, the key with each blank an underscore, with no counter asked for (KC-3).
cat > "$SANDBOX/kept.sh" <<'KC'
. "$1/proof.sh" && _proof_reader_load && proof_hold_begin && _proof_derive_ready "$2" || exit 5
trap proof_hold_end EXIT
p="$2"; a="$3"
{ yes 'why=a kept line — of the size a long run keeps, 60 bytes' | head -9999; echo; } > "$a"
big() { cat "$a"; }
kept() { _proof_derive kept-state "$p" big; }
label() { ( set -x; _proof_derive none "$p" false ) 2>&1 > /dev/null | grep -c 'code=[0-9]*_'; }  # the traced lines holding a label
kept > /dev/null; big() { return 3; }
kept | cmp - "$a" && _proof_kept_had "$p" | cmp - "$a" && echo "whole $(label) $(export BIONIC_COUNT="$a.n"; label)"
KC
KC_R="$(cd "$R_TE" && LANG=en_US.UTF-8 LC_ALL= TMPDIR="$SANDBOX" /bin/bash "$SANDBOX/kept.sh" "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$TE_PLAN" "$SANDBOX/ans" 2>&1)"
expect_regex "KC-1 590 KB come back whole to both readers" '^whole ' "$KC_R"
expect_regex "KC-3 an answer worked out uncounted builds no label, and a counted one does (lines|lines)" ' 0 [1-9][0-9]*$' "$KC_R"

section "LATE — a check out of time refuses only an act that is hard to undo; the rest goes ahead, logged unchecked"
# fails-when: the command wall reads no words before its clock, so a late commit, push or deletion runs, or a late listing
# is refused (LT-1 to LT-4); a late listing writes no line, or a refusal's (LT-4); a listing judged in time writes one (LT-5);
# an agent start late after its record is refused or leaves no line, or a start late before its record goes ahead (LT-6, LT-7).
R_LT="$(mk_repo late)"; LT_PLAN="$R_LT/.bionic/docs/plans/epic-01-demo/wave-01-n.plan.md"
bound_marker "$R_LT" "$SID" "$(plan_fixture --current 5 "$LT_PLAN" wave)"
# One late turn end in the form an older log holds, which the report counts with the new ones (LT-10).
printf 'run/v1|ev=hand|what=turn-end-unjudged|deadline=1|why=ran out of time|at=2026-10-04T00:00:30Z\n' >> "$(run_log "$LT_PLAN")"
seal_fixture "$LT_PLAN" "$(run_log "$LT_PLAN")"
lt_hands() { /usr/bin/grep -h "|ev=hand|what=$1|" "$(run_log "$LT_PLAN")" 2>/dev/null | /usr/bin/grep -c . ; }
lt_wall() {  # <command> [slow] -> one call of the command wall on it
  jq -c --arg d "$R_LT" --arg c "$1" --arg e "${LT_E-}" '.cwd = $d | .tool_input += {command: $c, description: $e}' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/lt.json"
  rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"; ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/lt.json" "$R_LT" "${2:-}"
}
lt_n=0
for lt_c in "git commit -m x" "git push origin feature/t4" "rm -f README.md"; do
  lt_n=$((lt_n + 1)); lt_wall "$lt_c" slow
  expect_eq "LT-$lt_n '$lt_c', slowed past its deadline: refused late, a deny on stdout" "0||fired" "$HT_RC|$(dl_late_out)|$(ht_fired)"
  expect_contains "LT-$lt_n …for time" "ran out of time" "$HT_ERR"
  dl_until '[ "$(lt_hands wall-late)" = "$lt_n" ]'
  expect_eq "LT-$lt_n …with one wall-late hand line more" "$lt_n" "$(lt_hands wall-late)"
done
lt_wall "ls -la" slow
expect_eq "LT-4 a listing slowed past its deadline goes ahead: exit 0, silent on both streams" "0|||fired" "$HT_RC|$HT_OUT|$HT_ERR|$(ht_fired)"
dl_until '[ "$(lt_hands command-unjudged)" = 1 ]'
expect_eq "LT-4 …and the log says it went unchecked: one command-unjudged line, no refusal's more" "1|3" \
  "$(lt_hands command-unjudged)|$(lt_hands wall-late)"
lt_wall "ls -la"
expect_eq "LT-5 the listing judged in time passes, its deadline unfired, and writes no line" "0||1" "$HT_RC|$(ht_fired)|$(lt_hands command-unjudged)"
# fails-when: the late arm reads its own words, not the table's screen, so a host or bionic command slowed past its
# deadline runs unjudged, after a line break too, or a read is refused for a word its description names (LT-8).
while IFS='|' read -r lt_w lt_c LT_E; do
  lt_wall "$(printf '%b' "$lt_c")" slow
  expect_eq "LT-8 '$lt_c', slowed: ${lt_w:-refused}" "$lt_w|fired" "$(dl_late_out)|$(ht_fired)"
done <<'LT8_EOF'
|gh pr create --title x --body y
|gh release create v9
|gh secret set X --body y
|gh pr view
|npm publish
|echo hi\ngh pr create
|bash session-poker.sh waive T1
no deny on stdout|git status|push to gh
LT8_EOF
lt_agent() {  # <name> -> an agent start's payload, in the late repo
  jq -nc --arg s "$SID" --arg d "$R_LT" --arg n "$1" '{session_id:$s,cwd:$d,hook_event_name:"PreToolUse",tool_name:"Agent",
    tool_use_id:("toolu_" + $n),tool_input:{subagent_type:"bionic:implementor",name:$n,description:"x",prompt:"Your task: x."}}' > "$SANDBOX/in/lt-$1.json"
}
lt_roster() { /usr/bin/grep -h "|name=$1|" "$R_LT/.bionic/tmp/roster-$SID.state" 2>/dev/null | /usr/bin/grep -oE 'status=[a-z]+' | xargs; }
lt_agent lt0; ht_late "$BIONIC_HOOKS_DIR/dispatch-preflight.sh" "$SANDBOX/in/lt-lt0.json" "$R_LT"
expect_eq "LT-6 an agent start judged in time is refused here (a deny), and its record closed" "|status=launching status=refused" \
  "$(dl_late_out)|$(lt_roster lt0)"
lt_agent lt1; rm -f "$HT_SLOW/armed" "$HT_SLOW/fired" "$R_LT/.bionic/tmp/preflight-$SID.state"
HT_ARGS='*preflight-probe.sh*' ht_late "$BIONIC_HOOKS_DIR/dispatch-preflight.sh" "$SANDBOX/in/lt-lt1.json" "$R_LT" "$HT_PROBE"
expect_eq "LT-6 the same start held past its deadline at the environment check, after its record: it goes ahead, silent" \
  "0|||fired" "$HT_RC|$HT_OUT|$HT_ERR|$(ht_fired)"
expect_eq "LT-6 …its launch left recorded, not refused, for the recorder, and the log says it went unchecked" "status=launching|1" \
  "$(lt_roster lt1)|$(lt_hands dispatch-unjudged)"
lt_agent lt2; rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"
HT_ARGS='*_roster_open_of(ENVIRON*' ht_late "$BIONIC_HOOKS_DIR/dispatch-preflight.sh" "$SANDBOX/in/lt-lt2.json" "$R_LT" "$HT_SLOW"
expect_eq "LT-7 a start held past its deadline before its record is refused for time, and leaves no row" "|fired|" \
  "$(dl_late_out)|$(ht_fired)|$(lt_roster lt2)"
expect_contains "LT-7 …in the deadline's words" "ran out of time" "$HT_ERR"
expect_eq "LT-7 …and no unchecked line" "1" "$(lt_hands dispatch-unjudged)"
# fails-when: a late turn end prints anything or leaves no event (LT-9); the report leaves one out, or counts a late command
# or dispatch with them (LT-10).
jq -nc --arg s "$SID" --arg d "$R_LT" '{session_id:$s,cwd:$d,hook_event_name:"Stop",stop_hook_active:false}' > "$SANDBOX/in/lt-stop.json"
lt_share() {  # -> the situation report's share of the turn ends out of time
  (cd "$R_LT" && env HOME="$FAKE_HOME" TMPDIR="$HT_TMP" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
    BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep "$LT_PLAN" 2>&1) \
    | sed -nE 's/^turn ends out of time: ([0-9]+ of [0-9]+ \([0-9]+%\)) .*/\1/p'
}
expect_eq "LT-10 the report counts the one late turn end of the older form" "1 of 1 (100%)" "$(lt_share)"
for lt_n in 1 2 3; do
  ht_late "$BIONIC_HOOKS_DIR/stop.sh" "$SANDBOX/in/lt-stop.json" "$R_LT" slow
  expect_eq "LT-9 turn end $lt_n, slowed past its deadline: it ends, nothing for the person on either stream" "0|||fired" \
    "$HT_RC|$HT_OUT|$HT_ERR|$(ht_fired)"
  expect_eq "LT-9 …and the log holds its event" "$lt_n" "$(/usr/bin/grep -c '|ev=stop|.*|late=' "$(run_log "$LT_PLAN")")"
done
expect_eq "LT-10 …and the three since it, and no late command or dispatch" "4 of 4 (100%)" "$(lt_share)"

finish
