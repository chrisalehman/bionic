// A tool of bionic's from end to end: what the table of tools shows is what Claude is offered, and what Claude is offered is answered.
// Everything goes through the stub, by the plugin's own declaration.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { ENTRANCES } from "../../payload/ts/claude-code/list-source.ts";
import { failed, succeeded } from "../../payload/ts/core/result.ts";
import { BIONIC_VERSION } from "../../payload/ts/core/version.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { runningVersion } from "../../payload/ts/operations/tools/setup.ts";
import { OFFERED, TOOLS } from "../../payload/ts/tool-calls/table.ts";
import { instead, planted, session, SHIPPED, world } from "../start/planted.ts";

const SETUP_VERSION = `${OWN_TOOL}setup_version`;

/** The version a core of this plugin gives of itself as it opens the exchange with Claude Code. */
async function toldClaudeCode(plugin: string): Promise<string> {
  const core = Bun.spawn([process.execPath, join(plugin, "ts/main.ts")], { stdin: "pipe", stdout: "pipe", stderr: "inherit" });
  core.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", id: 1, method: "initialize" })}\n`);
  await core.stdin.end();
  const { result } = JSON.parse(await new Response(core.stdout).text()) as { readonly result: { readonly serverInfo: { readonly version: string } } };
  return result.serverInfo.version;
}

describe("TOOL", () => {
  test("Claude is offered the tools of the table and no other, each with the arguments of its line", async () => {
    await using claude = session();
    const offered = await claude.tools();
    expect(offered.map(({ name }) => name)).toEqual(Object.keys(TOOLS).map((name) => `${OWN_TOOL}${name}`));
    expect(offered).toEqual([{
      name: SETUP_VERSION, atOnce: false, description: "Says which version of bionic runs in this session, and the folder it runs from. It changes nothing.",
      input: { type: "object", properties: {}, additionalProperties: false },
    }]);
  });

  test("no tool has the name of an event's entrance, so that no call has two that answer it", () => {
    const entrances = new Set(ENTRANCES.map(({ name }) => name));
    expect(entrances.has("before-bionic-tool")).toBe(true);
    expect(OFFERED.filter(({ name }) => entrances.has(name))).toEqual([]);
  });

  test("`setup version` says the version of the program and the folder this session runs it from, with the event before it heard first", async () => {
    await using claude = session();
    const called = await claude.call(SETUP_VERSION, {});
    expect(called.before).toMatchObject({ decision: "none", entries: [{ tool: "before-bionic-tool", came: "answer" }], context: [] });
    expect([called.asked, called.ran, called.result]).toEqual([null, true, { text: `bionic ${BIONIC_VERSION}. This session runs it, from ${SHIPPED}.`, failed: false }]);
    expect(claude.printed()).toBe("");
  });

  test("the version is the one the core tells Claude Code, and the folder is the one it runs from, whatever the plugin's declaration says", async () => {
    await using shipped = session();
    const plugin = planted({ "ts/core/version.ts": instead(`"${BIONIC_VERSION}"`, '"9.8.7"'), ".claude-plugin/plugin.json": (text) => text.replace(/"version": "[^"]*"/, '"version": "1.2.3"') });
    await using changed = session(plugin);
    for (const [claude, folder, version] of [[shipped, SHIPPED, BIONIC_VERSION], [changed, plugin, "9.8.7"]] as const) {
      expect([await toldClaudeCode(folder), (await claude.call(SETUP_VERSION, {})).result.text]).toEqual([version, `bionic ${version}. This session runs it, from ${folder}.`]);
    }
  });

  test("where the environment names no folder of the plugin, no version is said", () => {
    expect(runningVersion({ plugin: failed({ name: "CLAUDE_PLUGIN_ROOT", why: "absent" }) })).toEqual(failed({ name: "CLAUDE_PLUGIN_ROOT", why: "absent" }));
    expect(runningVersion({ plugin: succeeded(SHIPPED) })).toEqual(succeeded({ version: BIONIC_VERSION, folder: SHIPPED }));
    expect(String(wordingOfMessage({ message: "setup-version-no-folder", facts: { name: "CLAUDE_PLUGIN_ROOT" } }))).toContain("CLAUDE_PLUGIN_ROOT holds no whole path");
  });

  test("an argument the tool's line does not show is refused, and nothing of it is repeated", async () => {
    await using claude = session();
    for (const given of [{ folder: "/elsewhere" }, { verbose: true }, { toString: 1 }]) {
      const { ran, result } = await claude.call(SETUP_VERSION, given);
      expect([ran, result]).toEqual([true, { text: "bionic: setup_version did nothing, because its arguments are not those it takes. It takes none. Call it again so.", failed: true }]);
    }
    expect((await claude.call(SETUP_VERSION, {})).result.failed).toBe(false);
  });

  test("a name the table does not show is no tool, and its call leaves nothing in the store", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    for (const name of ["setup_doctor", "setup version", "toString", "__proto__", ""]) {
      const { text, failed: isFailed } = await claude.send(name, {}, "toolu_none");
      expect([name, isFailed, text.startsWith("MCP error: ")]).toEqual([name, true, true]);
    }
    expect(existsSync(join(one.git, "bionic-3"))).toBe(true);
    expect(existsSync(join(one.git, "bionic-3/calls"))).toBe(false);
  });
});
