// A tool of bionic's from end to end: what the table of tools shows is what Claude is offered, and what Claude is offered is answered.
// Everything goes through the stub, by the plugin's own declaration.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { ENTRANCES } from "../../payload/ts/claude-code/list-source.ts";
import { failed, succeeded } from "../../payload/ts/core/result.ts";
import { versionIn } from "../../payload/ts/formats/documents/plugin-declaration.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { runningVersion } from "../../payload/ts/operations/tools/setup.ts";
import { OFFERED, TOOLS } from "../../payload/ts/tool-calls/table.ts";
import { planted, session, SHIPPED, world } from "../start/planted.ts";

const DECLARATION = ".claude-plugin/plugin.json";
const VERSION = `${OWN_TOOL}setup_version`;
const shippedVersion = (JSON.parse(readFileSync(join(SHIPPED, DECLARATION), "utf8")) as { readonly version: string }).version;

describe("TOOL", () => {
  test("Claude is offered the tools of the table and no other, each with the arguments of its line", async () => {
    await using claude = session();
    const offered = await claude.tools();
    expect(offered.map(({ name }) => name)).toEqual(Object.keys(TOOLS).map((name) => `${OWN_TOOL}${name}`));
    expect(offered).toEqual([{
      name: VERSION, atOnce: false, description: "Says which version of bionic runs in this session, and the folder it runs from. It changes nothing.",
      input: { type: "object", properties: {}, additionalProperties: false },
    }]);
  });

  test("no tool has the name of an event's entrance, so that no call has two that answer it", () => {
    const entrances = new Set(ENTRANCES.map(({ name }) => name));
    expect(entrances.has("before-bionic-tool")).toBe(true);
    expect(OFFERED.filter(({ name }) => entrances.has(name))).toEqual([]);
  });

  test("`setup version` says the version the plugin declares and the folder this session runs it from, with the event before it heard first", async () => {
    await using claude = session();
    const called = await claude.call(VERSION, {});
    expect(called.before).toMatchObject({ decision: "none", entries: [{ tool: "before-bionic-tool", came: "answer" }], context: [] });
    expect([called.asked, called.ran, called.result]).toEqual([null, true, { text: `bionic ${shippedVersion}. This session runs it, from ${SHIPPED}.`, failed: false }]);
    expect(claude.printed()).toBe("");
  });

  test("the version and the folder are those of the plugin that runs, and a declaration without a version is said to have none", async () => {
    for (const [change, says] of [
      [(text: string) => text.replace(`"version": "${shippedVersion}"`, '"version": "9.8.7"'), "bionic 9.8.7."],
      [(text: string) => text.replace(`"version": "${shippedVersion}",`, ""), "bionic of an unknown version."],
    ] as const) {
      const plugin = planted({ [DECLARATION]: change });
      await using claude = session(plugin);
      expect((await claude.call(VERSION, {})).result).toEqual({ text: `${says} This session runs it, from ${plugin}.`, failed: false });
    }
  });

  test("where the environment names no folder of the plugin, no version is said", async () => {
    expect(await runningVersion({ plugin: failed({ name: "CLAUDE_PLUGIN_ROOT", why: "absent" }) })).toEqual(failed({ name: "CLAUDE_PLUGIN_ROOT", why: "absent" }));
    expect(await runningVersion({ plugin: succeeded(SHIPPED) })).toEqual(succeeded({ version: shippedVersion, folder: SHIPPED }));
    expect(String(wordingOfMessage({ message: "setup-version-no-folder", facts: { name: "CLAUDE_PLUGIN_ROOT" } }))).toContain("CLAUDE_PLUGIN_ROOT holds no whole path");
  });

  test("an argument the tool's line does not show is refused, and nothing of it is repeated", async () => {
    await using claude = session();
    for (const given of [{ folder: "/elsewhere" }, { verbose: true }, { toString: 1 }]) {
      const { ran, result } = await claude.call(VERSION, given);
      expect([ran, result]).toEqual([true, { text: "bionic: setup_version did nothing, because its arguments are not those it takes. It takes none. Call it again so.", failed: true }]);
    }
    expect((await claude.call(VERSION, {})).result.failed).toBe(false);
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

  test("a declaration's version is its text, and anything else is none", () => {
    const given = (text: string) => versionIn(succeeded(new TextEncoder().encode(text)));
    expect(given('{"name": "bionic", "version": "3.0.0"}')).toBe("3.0.0");
    for (const text of ['{"name": "bionic"}', '{"version": 3}', '{"version": ""}', '{"version": "3.0.0\\nand more"}', '{"of": {"version": "3.0.0"}}', "[]", "no json", ""]) expect([text, given(text)]).toEqual([text, null]);
    expect(versionIn(succeeded(null))).toBeNull();
    expect(versionIn(succeeded(Uint8Array.of(0xff)))).toBeNull();
    expect(versionIn(failed("EACCES"))).toBeNull();
  });
});
