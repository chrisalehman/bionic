// A world whose kept state decides what is said at every listed event, and the event that asks for it. What the state is moved, taken away
// or written over in is a copy, so a test holds what is said there against what is said where it stands.
import { cpSync, renameSync } from "node:fs";
import { dirname, join } from "node:path";
import type { EventName } from "../../payload/ts/events/table.ts";
import { idOf } from "../formats/samples.ts";
import { planted, session, SHIPPED, type World } from "../start/planted.ts";
import type { Heard } from "../stub/claude-code.ts";
import { MEASURES_NOTHING_ITSELF } from "./admission-record.ts";
import { copiedWorld } from "./copied-world.ts";
import { TESTS, worldOf } from "./guarded-command.ts";
import { reported, type Sent } from "./listed-event.ts";
import { LATE } from "./monitored-run.ts";
import { keepJoin, SESSION } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";
import { digestAt, keepBrief, keepInRun, RUN } from "./run-on-disk.ts";
import { intended } from "./shell-call.ts";
import { keep } from "./submitted-prompt.ts";

/** An agent that writes, with its worktree, and one that reads and leaves a report. */
const DIGGER = { agent_id: "a1", agent_type: "bionic:implementor" };
const READER = { agent_id: "a2", agent_type: "bionic:critic" };
const REPORT = ".bionic/docs/record/R1.md";
const TEST_RUN = "toolu_test";

/** A run at work with its two agents, each told something it has not read, an action that is due and a test run that was not reported. */
const atWork = (): World => copiedWorld("state that decides", () => {
  const run = idOf("run", RUN);
  const started = (agent: string, name: string, role: string) => ({ kind: "agent-started", agentCall: idOf("tool-call", `toolu_${agent}`), name, role, run, brief: idOf("document", `b-${name}`) } as const);
  const one = worldOf({
    worktrees: { w1: { agent: "digger", task: "T1" }, w2: { agent: "walker", task: "T2" } },
    run: [
      { kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") },
      { kind: "instruction-given", instruction: idOf("instruction", "1"), words: "dig deeper", task: null, agent: null, own: null, direction: null },
    ],
    entries: [
      { ...started("a1", "digger", DIGGER.agent_type), task: idOf("task", "T1"), worktree: idOf("worktree", "w1") },
      { ...started("a2", "reader", READER.agent_type), task: null, worktree: null },
    ],
  });
  for (const agent of ["a1", "a2"]) keepJoin(one, `toolu_${agent}`, agent, at(3));
  rendered(one, { digger: ["Expected artifact: out/T1.md", "Files: a.ts"], reader: [`Expected artifact: ${REPORT}`, "Questions: evidence"] });
  keepInRun(one, at(3), ["b-digger", "b-reader"].map((document) => ({ kind: "document-rendered", document: idOf("document", document), digest: digestAt(join(one.project, ".bionic/state/runs", RUN, document, "document.md")) })));
  keep(one, 600, { kind: "turn-started", turn: 3 }, LATE);
  intended(one, { call: TEST_RUN });
  return one;
});
/** Puts these lines in the state folder as the brief of each agent. */
export function rendered(one: World, briefs: Readonly<Record<"digger" | "reader", readonly string[]>>): void {
  keepBrief(one, "b-digger", "Expected duration: 30 min", ...briefs.digger);
  keepBrief(one, "b-reader", "Expected duration: 30 min", ...briefs.reader);
}

/** What each event is sent with, so that the state decides what is said of it. One that is not named here is sent as its sample is. */
const ASKS: { readonly [Name in EventName]?: (one: World) => Sent } = {
  "before-shell-command": () => ({ tool_input: { command: "git push origin work:main" } }),
  "before-file-write": ({ project }) => ({ ...DIGGER, tool_input: { file_path: join(project, ".worktrees/w2/a.ts"), content: "one\n" } }),
  "before-agent-start": () => ({ tool_input: startOf("digger") }),
  "before-task-stop": () => ({ tool_input: { task_id: "nobody" } }),
  // A session that bionic is not active in yet: it is told of the runs that are open.
  "before-skill": () => ({ session_id: "opens" }),
  "before-bionic-tool": () => ({ tool_name: "mcp__plugin_bionic_core__standing_rule", tool_input: { text: "Dig by hand." } }),
  "after-tool-call": () => ({ ...DIGGER, tool_name: "Read", tool_input: { file_path: "a.ts" }, tool_response: {} }),
  "after-failed-shell-command": () => ({ tool_use_id: TEST_RUN, tool_input: { command: TESTS }, error: "The command was interrupted.", is_interrupt: true }),
  "agent-start": () => DIGGER,
  "agent-start-task-pages": () => DIGGER,
  "agent-start-review-pages": () => READER,
  "agent-turn-end": () => DIGGER,
  "prompt-submitted": () => ({ prompt: "go on" }),
  "command-page-expanded": () => ({ session_id: "opens", command_name: "bionic:canonical-sdlc" }),
  "permission-request": ({ project }) => ({ ...READER, permission_mode: "auto", tool_name: "Write", tool_input: { file_path: join(project, REPORT), content: "one\n" } }),
};

/** What is decided of an event, and why. */
export const decided = ({ decision, reasons }: Heard): readonly unknown[] => [decision, reasons];
export const PASSED = ["none", []];
/** A brief in the words of its start alone, with all that an agent that writes is asked to have in it. */
export const BRIEF = ["Expected duration: 30 min", "Expected artifact: .bionic/docs/record/a.md", "Files: a.ts"].join("\n");
export const startOf = (name: string, role = DIGGER.agent_type) => ({ description: "dig", prompt: BRIEF, subagent_type: role, name, run_in_background: true });

let plugin: string | null = null;
/** The plugin as it ships with its pages, but for its own measuring of the machine. */
function quietPlugin(): string {
  if (plugin !== null) return plugin;
  const made = planted(MEASURES_NOTHING_ITSELF);
  cpSync(join(SHIPPED, "context"), join(made, "context"), { recursive: true });
  return plugin = made;
}

/** What is said of an event in such a world, once its state was changed so. Every path in it begins at `<top>`, and every key ends alike: it covers the paths of a refusal's facts. */
export async function saidOnce(name: EventName, change: (one: World) => void = () => {}): Promise<unknown> {
  const one = atWork();
  change(one);
  await using claude = session(quietPlugin(), { session: SESSION }, one);
  const heard = await reported(claude, name, { cwd: one.project, ...ASKS[name]?.(one) });
  return JSON.parse(JSON.stringify(heard).replaceAll(dirname(one.project), "<top>").replaceAll(/\.[0-9a-f]{12}\b/g, ".<key>")) as unknown;
}
/** Takes the protected store away, and gives where it went. */
export function storeTakenAway({ git, project }: World): string {
  const away = join(dirname(project), "away");
  renameSync(join(git, "bionic-3"), away);
  return away;
}
