// Who may call a tool of bionic's own, by what its line in the table says and who calls.
import { refuses } from "../../core/rule.ts";
import type { AgentEntry } from "../agents/types.ts";
import type { MayCall } from "./types.ts";

/** What the line of a tool says of who may call it. */
interface ForWhom {
  readonly mayCall: MayCall;
  /** Null where no other session may call the tool at all. */
  readonly writesToRun: boolean | null;
  /** The kinds of entry the principal's direction is put into. */
  readonly directed: readonly string[];
}
type CalledBy =
  | { readonly is: "orchestrator" }
  | { readonly is: "another-session" }
  | { readonly is: "agent"; readonly entry: Pick<AgentEntry, "name" | "task"> | null };
interface ToolCalled {
  readonly tool: string;
  readonly line: ForWhom;
  /** Null where the run of the one who calls was not looked up, so that nobody can say who it is. */
  readonly caller: CalledBy | null;
  /** The agent and the task the call names. Null where its tool takes no such argument. */
  readonly about: { readonly agent: string | null; readonly task: string | null };
}

/** Whom a tool is for, where that is not anyone. */
type Only = "orchestrator" | "orchestrator-or-own-agent" | "main-thread" | "session-of-the-run";
type NotForThem = { readonly tool: string; readonly only: Only; readonly by: "agent" | "another-session" | "not-known" | "agent-not-recorded" };

/** Beginning a run or taking one up names the orchestrator, so no session could come to direct a run if only its orchestrator might. */
function onlyOf({ mayCall, writesToRun, directed }: ForWhom): Only | null {
  if (directed.includes("orchestrator-named")) return "main-thread";
  if (mayCall !== "anyone") return mayCall;
  return writesToRun === false ? null : "session-of-the-run";
}

/** What the call names is the agent's own: it names something, and each thing it names is what the agent's entry holds. */
function isOwn({ name, task }: Pick<AgentEntry, "name" | "task">, about: ToolCalled["about"]): boolean {
  const named = [[about.agent, name], [about.task, task]].filter(([given]) => given !== null);
  return named.length > 0 && named.every(([given, own]) => given === own);
}

/** Any other than the orchestrator, which may call all of them. */
function mayCallIt(only: Only, by: Exclude<CalledBy, { readonly is: "orchestrator" }>, about: ToolCalled["about"]): boolean {
  if (by.is === "another-session") return only === "main-thread";
  return only === "session-of-the-run" || (only === "orchestrator-or-own-agent" && by.entry !== null && isOwn(by.entry, about));
}

export const toolIsForItsCaller = refuses({
  name: "tool-is-for-its-caller",
  decides: "A tool is carried out only for a caller its line allows: one that is not for anyone for the orchestrator, and two of these for the agent they are about; one that writes to a run not for another session; and one that names a run's orchestrator for the main thread of any session. Until it was looked up who calls, each of these is refused.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ tool, line, caller, about }: ToolCalled): NotForThem | null => {
    const only = onlyOf(line);
    if (only === null || caller?.is === "orchestrator" || (caller !== null && mayCallIt(only, caller, about))) return null;
    return { tool, only, by: caller === null ? "not-known" : caller.is === "agent" && caller.entry === null ? "agent-not-recorded" : caller.is };
  },
});
export const callerRules = [toolIsForItsCaller] as const;
