// Who may call a tool of bionic's own, by what its line in the table says and who calls.
import { refuses } from "../../core/rule.ts";
import type { AgentEntry } from "../agents/types.ts";
import type { Caller, MayCall } from "./types.ts";

interface ToolCalled {
  readonly tool: string;
  readonly mayCall: MayCall;
  /** Null where the run of the one who calls was not looked up, so that nobody can say who it is. */
  readonly caller: Caller | null;
  /** The agent and the task the call names. Null where its tool takes no such argument. */
  readonly about: { readonly agent: string | null; readonly task: string | null };
}

/** Whom a tool is for, where that is not anyone. */
type Only = Exclude<MayCall, "anyone">;
/** Any other than the orchestrator, which may call all of them. */
type NotTheOrchestrator = Exclude<Caller, { readonly is: "orchestrator" }>;
type NotForThem = { readonly tool: string; readonly only: Only; readonly by: NotTheOrchestrator["is"] | "not-known" | "agent-not-recorded" };

/** What the call names is the agent's own: it names something, and each thing it names is what the agent's entry holds. */
function isOwn({ name, task }: Pick<AgentEntry, "name" | "task">, about: ToolCalled["about"]): boolean {
  const named = [[about.agent, name], [about.task, task]].filter(([given]) => given !== null);
  return named.length > 0 && named.every(([given, own]) => given === own);
}

function mayCallIt(only: Only, by: NotTheOrchestrator, about: ToolCalled["about"]): boolean {
  if (by.is === "another-session") return only === "main-thread";
  return only === "orchestrator-or-any-agent" || (only === "orchestrator-or-own-agent" && by.entry !== null && isOwn(by.entry, about));
}

export const toolIsForItsCaller = refuses({
  name: "tool-is-for-its-caller",
  decides: "A tool is carried out only for a caller its line allows. The orchestrator may call every tool. Until it was looked up who calls, only a tool that is for anyone is carried out.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ tool, mayCall, caller, about }: ToolCalled): NotForThem | null => {
    if (mayCall === "anyone" || caller?.is === "orchestrator" || (caller !== null && mayCallIt(mayCall, caller, about))) return null;
    return { tool, only: mayCall, by: caller === null ? "not-known" : caller.is === "agent" && caller.entry === null ? "agent-not-recorded" : caller.is };
  },
});
export const callerRules = [toolIsForItsCaller] as const;
