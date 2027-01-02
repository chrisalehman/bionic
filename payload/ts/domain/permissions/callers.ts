// Who may call a tool of bionic's own, by what its line in the table says and who calls, and when the principal is asked before it runs.
import type { PermissionMode } from "../../core/calls.ts";
import { maskCommand } from "../../core/mask.ts";
import { asks, refuses } from "../../core/rule.ts";
import type { AgentEntry } from "../agents/types.ts";
import type { CalledTool, Caller, MayCall } from "./types.ts";

interface ToolCalled {
  readonly tool: string;
  readonly mayCall: MayCall;
  /** Null where nobody can say who calls. */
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
  decides: "A tool is carried out only for a caller its line allows. The orchestrator may call every tool. Where it cannot be told who calls, only a tool that is for anyone is.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ tool, mayCall, caller, about }: ToolCalled): NotForThem | null => {
    if (mayCall === "anyone" || caller?.is === "orchestrator" || (caller !== null && mayCallIt(mayCall, caller, about))) return null;
    return { tool, only: mayCall, by: caller === null ? "not-known" : caller.is === "agent" && caller.entry === null ? "agent-not-recorded" : caller.is };
  },
});

// ---- what is done on the principal's yes

interface Directing {
  readonly called: Pick<CalledTool, "tool" | "does" | "shown" | "directs" | "typed">;
  readonly permission: PermissionMode;
}
export const noYesAtThePromptInAutoMode = refuses({
  name: "no-yes-at-the-prompt-in-auto-mode",
  decides: "In auto mode a yes at the permission prompt does not count as the principal's, for it was not seen that the prompt reaches them there. A call that needs their yes does nothing, and Claude is told what they type in its place.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ called: { tool, directs, typed }, permission }: Directing): { readonly tool: string; readonly typed: readonly string[] } | null =>
    (directs && permission === "judged" ? { tool, typed: [...typed] } : null),
});
export const directingCallAsks = asks({
  name: "directing-call-asks",
  decides: "A call that would put something under the principal's name, or change the machine on their word, asks them at the permission prompt, each time, whatever they permitted before. They are shown what the tool does and every argument, with each secret covered.",
  appliesTo: "tool",
  decide: ({ called }: Pick<Directing, "called">): { readonly does: string; readonly given: readonly string[] } | null =>
    (called.directs ? { does: called.does, given: called.shown.map((raw) => maskCommand({ raw })) } : null),
});

export const callerRules = [toolIsForItsCaller, noYesAtThePromptInAutoMode, directingCallAsks] as const;
