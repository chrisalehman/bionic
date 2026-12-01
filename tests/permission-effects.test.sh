#!/bin/bash
# tests/permission-effects.test.sh — the effects reader judged THROUGH THE HOOK.
# Owns: where cmd_effects (cmd-class.sh) was confident and wrong, driven through hooks/permission-answer.sh with a real symlink: a write or delete lands outside the asker's grant while the reader said inside.
# Own suite because grant.test.sh §G5 calls grant_resolve directly; only payload -> reader -> resolver -> grant catches a `..` folded as text or a link made by the same command.
# Hermetic: one mktemp sandbox (project, asker's tree, a directory outside every root), HOME a scratch directory; the commands under test are never run.
# The symlink is real (`ln -s`), so the resolver walks the filesystem as it does live.
# Anti-vacuity: every deny sits beside an allow on the same fixture; §E3 proves the delete through honest links alone is allowed before the same delete after a cp or mv is denied.
# Usage: bash tests/permission-effects.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"

HOOK="${PA_TEST_HOOK:-$BIONIC_HOOKS_DIR/permission-answer.sh}"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/permission-effects-test.XXXXXX")" && pwd -P)"
cleanup() { chmod -R u+rwX "$SANDBOX" 2>/dev/null; rm -rf "$SANDBOX"; }
trap cleanup EXIT

HOME_FX="$SANDBOX/home"
mkdir -p "$HOME_FX" "$SANDBOX/plugins"
SID="pe0ffect-2222-3333-4444-555555555555"
BRANCH="wave/99-fx"
PLAN_BASE="wave-99-fx"

P="$SANDBOX/proj"
TREE="$P/.worktrees/25-T1"
OUT="$SANDBOX/outside"
mkdir -p "$P/hooks" "$P/.bionic/tmp" "$P/.bionic/docs/plans/epic-99" "$P/.bionic/docs/specs/epic-99" \
         "$P/.bionic/docs/record/$PLAN_BASE" "$OUT/sub" "$SANDBOX/proj-scratch"
git -C "$P" init -q 2>/dev/null
git -C "$P" checkout -q -b "$BRANCH" 2>/dev/null
git -C "$P" -c user.email=fx@example.invalid -c user.name=fx commit -q --allow-empty -m init 2>/dev/null
# The asker's tree is a real linked worktree: a recorded tree counts only when git lists it.
git -C "$P" worktree add -q -b wt/w99-T1 "$TREE" 2>/dev/null
mkdir -p "$TREE/a/sub" "$TREE/sub"
PLAN="$P/.bionic/docs/plans/epic-99/$PLAN_BASE.plan.md"
cat > "$PLAN" <<PEPLAN
---
canonical_sdlc_version: 15
intent: build
rigor: double
scale: wave
working-branch: $BRANCH
integration-branch: main
spec: specs/epic-99/$PLAN_BASE.spec.md
requirements: specs/epic-99/$PLAN_BASE.requirements.md
---

# fixture plan
PEPLAN
printf 'run/v1|ev=step|n=4|at=2026-10-03T00:00:00Z\n' > "$P/.bionic/docs/record/$PLAN_BASE/run.log"
: > "$P/.bionic/docs/specs/epic-99/$PLAN_BASE.spec.md"
: > "$P/.bionic/docs/specs/epic-99/$PLAN_BASE.requirements.md"
printf 'plan=%s\n' "$PLAN" > "$P/.bionic/tmp/engaged-$SID.state"
: > "$P/hooks/x.sh"
: > "$TREE/a/f"

AID="aw99-T1-0974313b7a6b74f2"
roster_header > "$P/.bionic/tmp/roster-$SID.state"
roster_row_fixture status=confirmed session="$SID" name=w99-T1 agent_id="$AID" \
  subagent_type=bionic:senior-implementor deliverable="$P/.bionic/docs/record/$PLAN_BASE/T1.md" \
  >> "$P/.bionic/tmp/roster-$SID.state"
printf 'workspace/v1|session=%s|name=%s|path=%s|branch=wt/%s|base=abc1234|plan=none|at=2026-10-03T23:00:00Z\n' \
  "$SID" w99-T1 "$TREE" w99-T1 >> "$P/.bionic/tmp/workspaces-$SID.state"

# The link: inside the tree, pointing outside every root.
ln -s "$OUT/sub" "$TREE/link"

# payload <command> -> the PermissionRequest payload, cwd = the tree.
payload() {
  local ti
  ti="$(jq -n --arg c "$1" '{command:$c, description:"a fixture command"}')"
  jq -n --arg s "$SID" --arg c "$TREE" --arg sc "$SANDBOX/proj-scratch" --argjson ti "$ti" \
        --arg aid "$AID" --arg tp "$HOME_FX/.claude/projects/fx/$SID.jsonl" '
    {session_id:$s, transcript_path:$tp, cwd:$c, scratchpad_dir:$sc,
     permission_mode:"bypassPermissions", hook_event_name:"PermissionRequest",
     tool_name:"Bash", tool_input:$ti, permission_suggestions:[],
     agent_id:$aid, agent_type:"bionic:senior-implementor"}'
}

# drive <command> -> OUT_JSON; the hook runs as the platform runs it, from the project.
OUT_JSON=""
drive() {
  OUT_JSON="$(cd "$P" && payload "$1" | env HOME="$HOME_FX" CLAUDE_PROJECT_DIR="$P" \
      BIONIC_PLUGINS_DIR="$SANDBOX/plugins" CLAUDE_CODE_SESSION_ID="$SID" \
      bash "$HOOK" 2>/dev/null)"
}
behavior() { printf '%s' "$OUT_JSON" | jq -r '.hookSpecificOutput.decision.behavior // "none"' 2>/dev/null || printf 'bad'; }
message() { printf '%s' "$OUT_JSON" | jq -r '.hookSpecificOutput.decision.message // ""' 2>/dev/null; }

# answer_is <allow|deny> <label> <command>
answer_is() {
  drive "$3"
  expect_eq "$2 [${3//$SANDBOX/<sb>}]" "$1" "$(behavior)"
}

section "§E1 B1: a \`..\` after a link is decided by the resolver, not folded by the reader"

answer_is deny "E1.1 a write to tree/link/../escape lands outside: deny" "echo x > $TREE/link/../escape"
answer_is deny "E1.2 a cd into the link, then ../victim: deny" "cd $TREE/link && rm -rf ../victim"
answer_is deny "E1.3 a relative link/../victim from the tree: deny" "rm -rf link/../victim"
answer_is allow "E1.4 a write to tree/sub/../ok stays inside: allow" "echo x > $TREE/sub/../ok.txt"
answer_is allow "E1.5 a cd into a real directory, then ../a/f: allow" "cd $TREE/sub && rm -f ../a/f"
answer_is allow "E1.6 a relative sub/../ok from the tree: allow" "touch sub/../ok2.txt"

section "§E2 B2: a link the command makes, or a cp or mv that may carry one, is not resolved early"

answer_is deny "E2.1 ln -s outside, then rm beneath the new link: deny" "ln -s $OUT $TREE/nl1 && rm -rf $TREE/nl1/victim"
answer_is deny "E2.2 ln -s outside as a relative link, then write through it: deny" "ln -s $OUT nl2 && echo x > nl2/f"
answer_is deny "E2.3 ln -s outside, cd into it, then rm: deny" "ln -s $OUT $TREE/nl3 && cd $TREE/nl3 && rm -rf victim"
answer_is deny "E2.4 a hard link to main's hook, then a write to it: deny" "ln $P/hooks/x.sh $TREE/h && echo y > $TREE/h"
drive "ln -s $OUT $TREE/nl4"
answer_is deny "E2.6 cp -R, then rm beneath the copy: deny" "cp -R $TREE/a $TREE/b && rm -rf $TREE/b/sub"
answer_is deny "E2.7 mv, then rm beneath the destination: deny" "mv $TREE/a $TREE/b && rm -rf $TREE/b/sub"
answer_is deny "E2.8 mv, then a write AT the destination: deny" "mv $TREE/a $TREE/b && echo x > $TREE/b"
answer_is allow "E2.9 mkdir -p d && echo x > d/f stays allowed" "mkdir -p $TREE/d && echo x > $TREE/d/f"
answer_is allow "E2.10 a relative mkdir -p d && echo x > d/f stays allowed" "mkdir -p d2 && echo x > d2/f"
answer_is allow "E2.11 a cp with no later path beneath it is allowed" "cp $TREE/a/f $TREE/c.txt"

section "§E3 T19: after a cp or mv, a link already on disk can reach the destination by another spelling"
# Two honest links in the tree: rl -> rb inside, evil/sub -> outside; rl/evil/sub/victim resolves inside until `cp -R evil rb` makes rb/evil exist.
mkdir -p "$TREE/rb" "$TREE/evil"
ln -s "$TREE/rb" "$TREE/rl"
ln -s "$OUT" "$TREE/evil/sub"
expect_true "E3.0a tree/rl is a symlink into the tree" test -L "$TREE/rl"
expect_true "E3.0b tree/evil/sub is a symlink" test -L "$TREE/evil/sub"
expect_eq "E3.0c the kernel resolves tree/evil/sub outside" "$OUT" "$(cd -P "$TREE/evil/sub" && pwd -P)"
# Control: the delete through rl alone is allowed, so the denies are the cp before it, not the link.
answer_is allow "E3.0d control: the delete through rl alone resolves inside: allow" "rm -rf $TREE/rl/evil/sub/victim"
answer_is deny "E3.1 cp -R evil rb, then rm through rl and the copied link: deny" "cp -R $TREE/evil $TREE/rb && rm -rf $TREE/rl/evil/sub/victim"
answer_is deny "E3.2 mv evil rb, then rm through rl and the moved link: deny" "mv $TREE/evil $TREE/rb && rm -rf $TREE/rl/evil/sub/victim"
answer_is deny "E3.3 cp -R evil rb, then a write through rl: deny" "cp -R $TREE/evil $TREE/rb && echo x > $TREE/rl/evil/sub/f"
drive "cp -R $TREE/evil $TREE/rb && rm -rf $TREE/rl/evil/sub/victim"
answer_is allow "E3.5 a single cp inside the tree, nothing after it: allow" "cp $TREE/a/f $TREE/rb/g"
answer_is allow "E3.6 a relative single cp, nothing after it: allow" "cp a/f rl/g2"
answer_is allow "E3.7 mkdir -p d && echo x > d/f through the honest link: allow" "mkdir -p $TREE/rl/d && echo x > $TREE/rl/d/f"

finish
