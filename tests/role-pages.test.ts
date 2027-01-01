// What a role's page says of the tools its agent has. The page takes from the agent the tools of Claude Code's own that the release's
// page takes, and no other: a list of the tools an agent has would take the tools of every other server with it. Who may call a tool of
// bionic's is decided at the event before the call, so the page promises nothing of a list, and tells its agent to call none of the
// tools that are the orchestrator's alone. Nothing the table of renames changed stands in it any more.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../payload/ts/claude-code/events-in.ts";
import { ROLE_NAMES } from "../payload/ts/domain/agents/roles.ts";
import { readHead } from "../payload/ts/formats/documents/head.ts";
import { bodyOf } from "../payload/ts/formats/documents/written-document.ts";
import { fileAt, FINAL_BUILD } from "../tools/ts/recorded.ts";
import { mentionsIn, renamed, RENAMES } from "../tools/ts/renames.ts";
import { ROOT } from "../tools/ts/sandbox.ts";
import { toolsThat } from "./tool-table/offered.ts";

const pathOf = (role: string): string => `agents/${role}.md`;
const PAGES = ROLE_NAMES.map((role) => ({ role, page: readFileSync(join(ROOT, pathOf(role)), "utf8"), released: fileAt(FINAL_BUILD, pathOf(role)) }));
const CRITIC = PAGES.find(({ role }) => role === "critic")?.page ?? "";

/** The settings by which Claude Code gives an agent its tools, or takes them. */
const TOOL_SETTINGS = ["tools", "disallowedTools", "mcpServers"];
const toolSettings = (page: string): readonly string[] =>
  readHead(bodyOf(page).lines.map(({ text }) => text)).head.stated.filter(({ key }) => TOOL_SETTINGS.includes(key)).map(({ key, words }) => `${key}: ${words}`);

const withoutHead = (page: string): string => page.replace(/^---\n.*?\n---\n/s, "");
/** The tools of bionic's a page tells its agent of that are the orchestrator's alone. */
const ORCHESTRATORS: readonly string[] = toolsThat(({ mayCall }) => mayCall === "orchestrator");
const toldOf = (page: string): readonly string[] => mentionsIn(withoutHead(page)).map(({ name }) => name);
const notItsAgents = (page: string): readonly string[] => toldOf(page).filter((name) => ORCHESTRATORS.includes(name));

/** What a list of tools could be said to do: to give an agent its tools, or to keep one from it. */
const SAYS_A_LIST_HOLDS = /\b(?:not|never|only|none|no)\b.*\b(?:offered|listed)\b|\b(?:offered|listed)\b.*\b(?:only|alone)\b|\blists?\b|\b(?:kept|keeps?|withheld|withholds?|taken|takes?|hidden|hides?)\b.*\bfrom (?:you|its|an?|the|this) ?(?:agent)?|\b(?:disallowed|allowed)-?tools\b|\b(?:have|has|limited to|restricted to)\b.*\bonly\b|\bonly\b.*\b(?:have|has)\b/i;
/** The sentences of a page that promise something of the tools an agent has. */
const promisesIn = (page: string): readonly string[] =>
  withoutHead(page).replace(/\s+/g, " ").split(/(?<=[.:;])\s/).filter((sentence) => /tools?\b/i.test(sentence) && SAYS_A_LIST_HOLDS.test(sentence));

test("no role's page still has the words of the release that the table of renames changed", () => {
  for (const { role, page } of PAGES) expect({ role, page: renamed(page, RENAMES) }).toEqual({ role, page });
  for (const { role, released } of PAGES) expect({ role, page: renamed(released, RENAMES) }).not.toEqual({ role, page: released });
});

describe("the tools of a role's agent", () => {
  test("are limited by its page as by the release's, and by no list of those it has", () => {
    for (const { role, page, released } of PAGES) expect({ role, settings: toolSettings(page) }).toEqual({ role, settings: toolSettings(released) });
    expect(toolSettings(CRITIC)).toEqual(["disallowedTools: Write, Edit, NotebookEdit, Agent"]);
  });

  test.each([
    ["a list of the tools it has", "tools: Read\n"],
    ["such a list with a tool on each line", "tools:\n  - Read\n"],
    ["a tool of another server", "disallowedTools: Write, Edit, NotebookEdit, Agent, mcp__other__read\n"],
    ["every tool of every server", "disallowedTools: mcp__*\n"],
    ["servers of its own", "mcpServers: other\n"],
  ])("a page that limits them otherwise is found: %s", (_what, line) => {
    expect(toolSettings(CRITIC.replace("---\n", `---\n${line}`))).not.toEqual(toolSettings(CRITIC));
  });

  test("that are the orchestrator's alone are none its page tells it of", () => {
    for (const { role, page } of PAGES) expect({ role, told: notItsAgents(page) }).toEqual({ role, told: [] });
    expect(toldOf(CRITIC)).toContain("evidence_check");
    expect(notItsAgents(`${CRITIC}\nThen call \`${OWN_TOOL}review_add\`.\n`)).toEqual(["review_add"]);
  });

  test("are promised by no page to be held by a list", () => {
    for (const { role, page } of PAGES) expect({ role, promises: promisesIn(page) }).toEqual({ role, promises: [] });
  });

  test.each([
    "A tool that is the orchestrator's is not offered to you.",
    "You are offered only the tools of your role.",
    "Your tools are those listed here alone.",
    "The list above keeps the other tools away.",
    "Every other tool is kept from you.",
    "The harness hides the orchestrator's tools from an agent.",
    "`disallowedTools` holds you to your role.",
    "You have only the tools of an agent.",
    "The only tools you have\nare an agent's.",
  ])("a promise is found: %s", (promise) => {
    expect(promisesIn(`${CRITIC}\n${promise}\n`)).toHaveLength(1);
  });
});
