// The two sides of every listed event, both made from the table of events: the entry of the plugin's list, by which Claude Code calls
// an entrance, and the entrance among the tools the core offers. So neither can name a field or an event the other does not.
import type { Json } from "../core/text/json.ts";
import { EVENT_NAMES, type EventName, type Line, TABLE } from "../events/table.ts";
import { CLAUDE_CODE_EVENT } from "./answers.ts";
import { namesOf, OWN_TOOL, SERVER, toolsOf } from "./events-in.ts";
import type { Offered } from "./protocol.ts";

/**
 * What an entry is matched against: a tool's name, a command page's, or how the session started. A text of letters, digits, `_`, `-`
 * and `|` is a list of whole names, and any other is a pattern that may match in the middle, so a pattern says both its ends. Null is
 * every event of the kind.
 */
const MATCHER: Readonly<Record<Line["on"], string | null>> = {
  "shell-command": toolsOf("shell-command").join("|"),
  "file-write": toolsOf("file-write").join("|"),
  "agent-start": toolsOf("agent-start").join("|"),
  "task-stop": toolsOf("task-stop").join("|"),
  "skill-start": toolsOf("skill-start").join("|"),
  tool: `^${OWN_TOOL}.+$`,
  "tool-call-ended": null,
  "shell-command-failed": "Bash",
  "agent-started": null,
  "turn-end": null,
  "agent-turn-end": null,
  prompt: null,
  // Claude Code names bionic's own command pages with the plugin's name before theirs. The one page that is known without it is the skill's.
  "command-page": "^(bionic:.+|canonical-sdlc)$",
  "permission-request": null,
  "session-started": "clear|compact",
};

/** Blocking on no usable answer, for an event that fails closed. Without it Claude Code takes a failure for "no objection". */
const entry = (name: EventName): Json => ({
  type: "mcp_tool",
  server: `plugin:bionic:${SERVER}`,
  tool: name,
  input: Object.fromEntries(namesOf(name).map((field) => [field, `\${${field}}`])),
  timeout: TABLE[name].limitSeconds,
  ...(TABLE[name].closed ? { onFailure: "block" } : {}),
});

/** The plugin's list of events, whole. */
export function pluginList(): Json {
  const events = new Map<string, Map<string | null, Json[]>>();
  for (const name of EVENT_NAMES) {
    const { on } = TABLE[name];
    const groups = events.get(CLAUDE_CODE_EVENT[on]) ?? new Map<string | null, Json[]>();
    groups.set(MATCHER[on], [...(groups.get(MATCHER[on]) ?? []), entry(name)]);
    events.set(CLAUDE_CODE_EVENT[on], groups);
  }
  const groupsOf = (groups: ReadonlyMap<string | null, Json[]>): Json => [...groups].map(([matcher, hooks]) => ({ ...(matcher === null ? {} : { matcher }), hooks }));
  // Claude Code loads a hooks module only where this names it, by its path from the list's own folder in the plugin.
  return { modules: ["../ts/hooks-module/register.ts"], hooks: Object.fromEntries([...events].map(([event, groups]) => [event, groupsOf(groups)])) };
}

/** The entrances, as the core offers them: to listed events and never to Claude. */
export const ENTRANCES: readonly Offered[] = EVENT_NAMES.map((name) => ({
  name,
  description: "Claude Code calls this when it reports an event. It is no tool for Claude.",
  arguments: { type: "object", properties: Object.fromEntries(namesOf(name).map((field) => [field, { type: "string" }])) },
  offered: "to-events",
}));
