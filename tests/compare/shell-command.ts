// A typed command put to both guardrails whole: the script of the released shell, and the event of the plugin as it ships. Each has a world
// of its own with the same things in it: a project on its working branch, a run at the step that builds, whose plan is approved, and the
// worktree of its one task, with the writing agent it was started for. Nothing runs the command.
import { join } from "node:path";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { idOf } from "../formats/samples.ts";
import { heardOf, kept, open, type Setting, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { put } from "../support/run-on-disk.ts";
import { shellAnswers } from "./tool.ts";

/** In a command `@P` is the folder of the project, `@C` that of Claude Code, and `@O` another repository, whose runner takes no single test file. */
export interface Typed {
  readonly command: string;
  /** The main thread where nothing is said, the agent of the one task, or one of a role that only reads. */
  readonly by?: "writer" | "reader";
  /** The call names no time limit. Each other one names a minute, which is short enough to stay where it is. */
  readonly unlimited?: true;
}
export interface Compared {
  readonly typed: Typed;
  /** `none`, `asks`, or the rules that refuse, in the order they are told. */
  readonly shell: string;
  readonly own: string;
}

const RUNNER_TEXT = "case $1 in --only) shift ;; esac\n";
const LIMIT_MS = 60_000;
const ROLES: { readonly [Who in NonNullable<Typed["by"]>]: string } = { writer: "bionic:implementor", reader: "bionic:critic" };

// ---- the shell

const ASK = `
  # One world for each shell that answers, made at its first question.
  W="\${SHELL_TREE%/tree}/world.$$"; P="$W/project"; SID=5e550000-0000-4000-8000-000000000001
  if [ ! -d "$W" ]; then (
    export BIONIC_SCRIPTS_DIR="$SHELL_TREE" BIONIC_HOOKS_DIR="$SHELL_TREE/payload/hooks" HOME="$W/home" CLAUDE_CONFIG_DIR="$W/claude" BIONIC_PLUGINS_DIR="$W/none" CLAUDE_CODE_SESSION_ID="$SID"
    mkdir -p "$W/home" "$W/claude/projects/-work" "$W/other/tests" "$P"; P="$(cd "$P" && pwd -P)"
    git -C "$W/other" init -q; echo 'for one in *.sh; do bash $one; done' > "$W/other/tests/run.sh"
    for lib in assert plan-fixture roster-row bound-marker; do . "$SHELL_TREE/tests/lib/$lib.sh"; done
    git -C "$P" init -q -b trunk; mkdir -p "$P/tests" "$P/.bionic/tmp" "$P/.worktrees"
    printf '.bionic/\\n.worktrees/\\n' > "$P/.gitignore"; printf '%s' '${RUNNER_TEXT}' > "$P/tests/run.sh"
    git -C "$P" add -A; git -C "$P" commit -qm seed; git -C "$P" checkout -q -b work; git -C "$P" worktree add -q -b wt/w1 "$P/.worktrees/w1" 2> /dev/null
    page="$(plan_fixture --current 4 "$P/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave '| T1 | 4 | build | a pond | digger | — | — | 30 | REQ-1 | a.ts | .worktrees/w1 | — | active |')"
    sed "s#^working-branch: .*#working-branch: work#; s#^base-sha: .*#base-sha: $(git -C "$P" rev-parse HEAD)#; s#^walk: exempt#integration-branch: trunk\\nwalk: exempt#" "$page" > "$W/page"; cat "$W/page" > "$page"
    seal_fixture "$page" "$(plan_fixture_log "$page")"; bound_marker "$P" "$SID" "$page"
    roster="$P/.bionic/tmp/roster-$SID.state"; roster_header > "$roster"; chmod 600 "$roster"
    roster_row_fixture session="$SID" name=digger agent_id=writer subagent_type=${ROLES.writer} plan="$page" >> "$roster"
    roster_row_fixture session="$SID" name=looker agent_id=reader subagent_type=${ROLES.reader} plan="$page" >> "$roster"
  ) > "$W.made" 2>&1; fi
  [ ! -s "$W.made" ] || { cat "$W.made"; return 1; }
  P="$(cd "$P" && pwd -P)"; c="\${1//@P/$P}"; c="\${c//@C/$W/claude}"; c="\${c//@O/$W/other}"
  jq -nc --arg s "$SID" --arg p "$P" --arg c "$c" --arg by "$2" --arg type "$3" --argjson limit "$4" '{session_id: $s, transcript_path: "/none.jsonl", cwd: $p, permission_mode: "default", hook_event_name: "PreToolUse", tool_name: "Bash", tool_use_id: "toolu_1",
      tool_input: ({command: $c} + (if $limit == 0 then {} else {timeout: $limit} end))} + (if $by == "" then {} else {agent_id: $by, agent_type: $type} end)' \\
    | env HOME="$W/home" CLAUDE_CONFIG_DIR="$W/claude" BIONIC_PLUGINS_DIR="$W/none" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= BIONIC_WALL_VERBOSE=1 bash "$SHELL_TREE/payload/hooks/bash-walls.sh" 2>&1`;

/** The rule that says what the shell says, by the words the shell opens its refusal on. A refusal that is not here is told as it stands. */
const RULES: readonly (readonly [said: RegExp, rule: string])[] = [
  [/^write refused — this changes the seal's home/, "no-command-into-protected-store"],
  [/^ask refused — bionic cannot read all this command runs/, "command-is-read-whole-to-be-asked"],
  [/^ask refused — an agent's command never goes to the person/, "agent-leaves-it-to-the-orchestrator"],
  [/^ask refused — this merge is held to no commit/, "merge-names-its-commit"],
  [/^push refused — main is a protected branch here/, "no-push-to-protected-branch"],
  [/^push refused — this is a force push/, "no-forced-push"],
  [/^push refused — bionic cannot read all this command runs/, "push-is-written-out"],
  [/^push refused — (?:where this push runs is unsure|this push runs on a protected branch)/, "push-runs-on-its-own-branch"],
  [/^commit refused — (?:the wall cannot follow this commit's move|cannot place this outside commit)/, "commit-lands-where-it-can-be-told"],
  [/^commit refused — the log holds no Step-3 approval/, "work-begins-on-an-approved-plan"],
  [/^sql refused — /, "no-destructive-database-statement"],
  [/^run refused — this command belongs in a subagent/, "heavy-command-goes-to-an-agent"],
  [/^commit refused — \S+: a read-only role never commits/, "no-commit-by-read-only-agent"],
  [/^suite-run refused — a backgrounded suite's result is never read/, "heavy-command-runs-in-the-foreground"],
  [/^suite-run refused — the follower runs the whole suite/, "no-full-test-run-by-an-agent"],
  [/^suite-run refused — use tests\/run\.sh --only /, "test-file-runs-through-the-runner"],
  [/^write refused — this writes the memory store/, "no-command-into-memory-store"],
  [/^stash refused — /, "no-stash-of-agents"],
];
function saidByTheShell(out: string): string {
  const decision = /"permissionDecision": "(\w+)"/.exec(out)?.[1];
  const refusals = [...out.matchAll(/(?:^|"|\\n)bionic: (\S+ refused — [^\n]*)/gm)].flatMap(([, line = ""]) => [RULES.find(([said]) => said.test(line))?.[1] ?? line]);
  return refusals.length > 0 ? [...new Set(refusals)].join(", ") : decision === undefined ? "none" : decision === "ask" ? "asks" : `${decision}: ${out}`;
}

// ---- the plugin

const WRITER: Setting["by"] = { type: ROLES.writer, joined: { worktree: "w1", task: "T1" } };
const settingOf = (by: Typed["by"]): Setting => ({
  tasks: ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |"], configuration: "\n", worktrees: { w1: { agent: "digger", task: "T1" } },
  run: [{ kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") }],
  ...(by === undefined ? {} : { by: by === "writer" ? WRITER : { type: ROLES.reader } }),
  then: ({ project, claudeHome }) => {
    for (const top of [project, join(project, ".worktrees/w1")]) put(join(top, "tests/run.sh"), RUNNER_TEXT);
    put(join(claudeHome, "other/tests/run.sh"), "for one in *.sh; do bash $one; done\n");
    git(join(claudeHome, "other"), "init", "-q");
  },
});

/** The plugin's answers to what one caller types, each under a call of its own in the one session. */
async function ownAnswers(by: Typed["by"], typed: readonly Typed[]): Promise<ReadonlyMap<Typed, string>> {
  const setting = settingOf(by);
  const one = worldOf(setting);
  await using claude = open(one, setting);
  const answers = new Map<Typed, string>();
  for (const [number, each] of typed.entries()) {
    const command = each.command.replaceAll("@P", one.project).replaceAll("@C", one.claudeHome).replaceAll("@O", join(one.claudeHome, "other"));
    const before = kept(one, "refused").length;
    const { decision, reasons, entries } = await heardOf(claude, one, command, setting, { call: `toolu_${number}`, ...(each.unlimited === true ? {} : { timeout: LIMIT_MS }) });
    const rules = kept(one, "refused").slice(before).flatMap((entry) => entry.rules);
    answers.set(each, entries.some(({ came }) => came !== "answer") ? `failed: ${reasons.join(" ")}` : decision === "refused" ? rules.join(", ") : decision === "asked" ? "asks" : decision);
  }
  return answers;
}

/** What each guardrail answers to each command, in the order they were given. */
export async function compared(typed: readonly Typed[], parts: number, limit?: number): Promise<readonly Compared[]> {
  const shell = await shellAnswers({
    commit: FINAL_BUILD, load: [], ask: ASK, inputs: typed, parts, ...(limit === undefined ? {} : { limit }),
    given: ({ command, by, unlimited }) => ({ args: [command, by ?? "", by === undefined ? "" : ROLES[by], unlimited === true ? "0" : String(LIMIT_MS)] }), read: ({ out }) => saidByTheShell(out),
  });
  const own = new Map<Typed, string>();
  for (const by of [undefined, "writer", "reader"] as const) {
    for (const [each, answer] of await ownAnswers(by, typed.filter((one) => one.by === by))) own.set(each, answer);
  }
  return shell.map(({ input, value }) => ({ typed: input, shell: value, own: own.get(input) ?? "not asked" }));
}
