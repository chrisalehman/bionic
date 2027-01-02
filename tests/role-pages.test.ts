// What a role's page tells its agent. Who may call a tool of bionic's is decided at the event before the call, so a page tells its agent
// to call none of the tools that are the orchestrator's alone. Nothing the table of renames changed stands in it any more: the comparison
// with the release applies the table to both pages, so it does not see a sentence that went back to the release's words.
import "./preload.ts";
import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../payload/ts/claude-code/events-in.ts";
import { ROLE_NAMES } from "../payload/ts/domain/agents/roles.ts";
import { fileAt, FINAL_BUILD } from "../tools/ts/recorded.ts";
import { mentionsIn, renamed, RENAMES } from "../tools/ts/renames.ts";
import { ROOT } from "../tools/ts/sandbox.ts";
import { toolsThat } from "./tool-table/offered.ts";

const pathOf = (role: string): string => `agents/${role}.md`;
const PAGES = ROLE_NAMES.map((role) => ({ role, page: readFileSync(join(ROOT, pathOf(role)), "utf8"), released: fileAt(FINAL_BUILD, pathOf(role)) }));
const CRITIC = PAGES.find(({ role }) => role === "critic")?.page ?? "";

/** The tools of bionic's a page tells its agent of, and those of them that are the orchestrator's alone. */
const ORCHESTRATORS: readonly string[] = toolsThat(({ mayCall }) => mayCall === "orchestrator");
const toldOf = (page: string): readonly string[] => mentionsIn(page).map(({ name }) => name);
const notItsAgents = (page: string): readonly string[] => toldOf(page).filter((name) => ORCHESTRATORS.includes(name));

test("no role's page still has the words of the release that the table of renames changed", () => {
  for (const { role, page } of PAGES) expect({ role, page: renamed(page, RENAMES) }).toEqual({ role, page });
  for (const { role, released } of PAGES) expect({ role, page: renamed(released, RENAMES) }).not.toEqual({ role, page: released });
});

test("no role's page tells its agent of a tool that is the orchestrator's alone", () => {
  for (const { role, page } of PAGES) expect({ role, told: notItsAgents(page) }).toEqual({ role, told: [] });
  expect(toldOf(CRITIC)).toContain("evidence_check");
  expect(notItsAgents(`${CRITIC}\nThen call \`${OWN_TOOL}review_add\`.\n`)).toEqual(["review_add"]);
});
