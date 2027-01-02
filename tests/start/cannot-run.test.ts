// The core cannot run, or cannot run well: whatever is wrong, a guardrail never lets its call through, and where there is a core at all
// it says in one sentence what is wrong and how it is mended. Everything goes through the stub, by the plugin's own declaration.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, readFileSync, renameSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { EVENT_NAMES, TABLE } from "../../payload/ts/events/table.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { reported } from "../support/listed-event.ts";
import { instead, planted, session, SHIPPED, type World, world } from "./planted.ts";

/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;

const CLOSED = EVENT_NAMES.filter((name) => TABLE[name].closed);
/** What came of each listed event: the reasons of a refusal, or what else it was. */
async function outcomes(claude: ClaudeCode): Promise<Readonly<Record<string, unknown>>> {
  const found: Record<string, unknown> = {};
  for (const name of EVENT_NAMES) {
    const { decision, reasons, context, notices } = await reported(claude, name);
    found[name] = decision === "refused" ? reasons : [decision, context, notices];
  }
  return found;
}
/** Every closed event refused for this one reason, and every other left to Claude Code. */
const refusing = (reason: unknown): Readonly<Record<string, unknown>> =>
  Object.fromEntries(EVENT_NAMES.map((name) => [name, CLOSED.includes(name) ? [reason] : ["none", [], []]]));

const BROKEN = "export const broken = ;\n";
const ANOTHER_TOOL = "setup_version";

describe("CANNOT-RUN", () => {
  test("each guardrail's entry is closed, so that the cases below ask every one of them", () => {
    expect(CLOSED).toEqual(["before-shell-command", "before-file-write", "before-agent-start", "before-task-stop", "before-skill", "before-bionic-tool", "command-page-expanded"]);
  });

  test("with no Bun on the path Claude Code blocks every closed event in its own words, and none of bionic's tools is offered", async () => {
    await using claude = session(SHIPPED, { env: { PATH: "/usr/bin:/bin" } });
    expect(await outcomes(claude)).toEqual(Object.fromEntries(EVENT_NAMES.map((name) => [name, CLOSED.includes(name) ? [containing('blocking because onFailure is "block"')] : ["none", [], []]])));
    expect(await claude.tools()).toEqual([]);
  });

  test("the core ends in the middle of a session: the next guardrail starts it again and is answered by it", async () => {
    await using claude = session();
    const before = await reported(claude, "before-file-write");
    expect(before).toMatchObject({ decision: "none", entries: [{ came: "answer" }] });
    await claude.endCore();
    expect(await reported(claude, "before-file-write")).toEqual(before);
  });

  test("on a Bun that is too old every closed event is refused with the one sentence that says so, and so is a call of any tool", async () => {
    const why = `bionic cannot run, because this is Bun ${Bun.version} and it needs 99.0.0 or later: ask the user to update Bun and then to start Claude Code again.`;
    await using claude = session(planted({ "ts/core/version.ts": instead('OLDEST_BUN = "1.5.0"', 'OLDEST_BUN = "99.0.0"') }));
    expect(await outcomes(claude)).toEqual(refusing(why));
    expect(await claude.send(ANOTHER_TOOL, {}, "toolu_1")).toEqual({ text: why, failed: true });
    expect(claude.printed()).toBe("");
  });

  test("an old Bun is named also where it cannot load the rest, for that is why", async () => {
    await using claude = session(planted({ "ts/core/version.ts": instead('OLDEST_BUN = "1.5.0"', 'OLDEST_BUN = "99.0.0"'), "ts/events/handlers.ts": () => BROKEN }));
    expect(await reported(claude, "before-shell-command")).toMatchObject({ decision: "refused", reasons: [containing("needs 99.0.0 or later")] });
  });

  // ---- a place of the store

  const places: readonly (readonly [string, (one: World) => void, (one: World) => string, string])[] = [
    ["a folder that may not be written", ({ project }) => chmodSync(project, 0o500), ({ project }) => join(project, ".bionic/state"), "EACCES"],
    ["a file where a folder is to stand", ({ git }) => writeFileSync(join(git, "bionic-3"), ""), ({ git }) => join(git, "bionic-3"), "what stands there is no folder"],
    ["a link on the way", ({ project, claudeHome }) => symlinkSync(claudeHome, join(project, ".bionic")), ({ project }) => join(project, ".bionic"), "a link stands there"],
    ["a git folder that cannot be found", ({ project, git }) => { renameSync(git, join(project, "moved")); writeFileSync(git, "gitdir: gone\n"); }, ({ project }) => join(project, "gone"), "no git folder stands there"],
    ["a folder of Claude Code's that is not known for it", ({ git, claudeHome }) => { mkdirSync(join(git, "bionic-3")); unlinkSync(join(claudeHome, "history.jsonl")); }, ({ claudeHome }) => join(claudeHome, "bionic-3"), "the folder above it is not known for git's or Claude Code's own"],
  ];
  for (const [name, spoil, place, fault] of places) {
    test(`${name} leaves a core that refuses every closed event and every tool, and names the place`, async () => {
      const one = world();
      spoil(one);
      await using claude = session(SHIPPED, {}, one);
      const why = `bionic cannot run, because it cannot make or use a folder for its records (${fault}, at ${place(one)}): ask the user to mend that and then to start Claude Code again.`;
      expect(await outcomes(claude)).toEqual(refusing(why));
      expect(await claude.send(ANOTHER_TOOL, {}, "toolu_1")).toEqual({ text: why, failed: true });
      expect(claude.printed()).toBe("");
    });
  }

  // ---- a file that does not load

  const unloaded: readonly (readonly [string, string, (text: string) => string, string])[] = [
    ["a file that does not parse", "ts/messages/rules/plan.ts", () => `export const wordings = {};\n${BROKEN}`, "ts/messages/rules/plan.ts:2"],
    ["a file that imports one that is not there", "ts/messages/tell/setup.ts", (text) => `import "./gone.ts";\n${text}`, "ts/messages/tell/setup.ts"],
    ["a file that imports a name nobody gives", "ts/events/turn-end.ts", instead("export const turnEnd", "export const turnEnds"), "ts/events/turn-end.ts"],
    ["a file that throws as it loads", "ts/claude-code/list-source.ts", (text) => `${text}throw new Error("as it loads");\n`, "ts/claude-code/list-source.ts"],
  ];
  for (const [name, path, change, place] of unloaded) {
    test(`${name} leaves a core that refuses every closed event and every tool, and names the file`, async () => {
      const plugin = planted({ [path]: change });
      await using claude = session(plugin);
      const found = await outcomes(claude);
      const said = String((await reported(claude, "before-shell-command")).reasons[0]);
      expect(found).toEqual(refusing(said));
      expect(said).toStartWith("bionic cannot run, because a file of it does not load (");
      expect(said).toContain(join(plugin, place));
      expect(said).toEndWith("): ask the user to install the plugin again and then to start Claude Code again.");
      expect(said).not.toContain("\n");
      expect(await claude.send(ANOTHER_TOOL, {}, "toolu_1")).toEqual({ text: said, failed: true });
      expect(await claude.send("before-shell-command", {}, "toolu_1")).toEqual({ text: said, failed: true });
      expect(claude.printed()).toBe("");
      // The core is the same one from the first call to the last: nothing of it ended.
      expect(await claude.tools()).toEqual([]);
    });
  }

  test("a core whose program does not load offers the entrance of every listed event, each hidden from Claude", async () => {
    const core = Bun.spawn([process.execPath, join(planted({ "ts/events/handlers.ts": () => BROKEN }), "ts/main.ts")], { stdin: "pipe", stdout: "pipe", stderr: "inherit" });
    for (const [id, method] of [[1, "initialize"], [2, "tools/list"]]) core.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", id, method })}\n`);
    await core.stdin.flush();
    let said = "";
    for await (const part of core.stdout.pipeThrough(new TextDecoderStream())) {
      said += part;
      if (said.split("\n").length === 3) void core.stdin.end();
    }
    const { result } = JSON.parse(said.split("\n")[1] ?? "") as { readonly result: { readonly tools: readonly unknown[] } };
    expect(result.tools).toEqual(EVENT_NAMES.map((name) => ({ name, description: "bionic did not load. This is no tool.", inputSchema: { type: "object" }, _meta: { ui: { visibility: ["app"] } } })));
  });

  /** The files that load with a file, by its imports that are no types. */
  function loadedWith(path: string, met = new Set<string>()): ReadonlySet<string> {
    if (met.has(path)) return met;
    met.add(path);
    for (const one of new Bun.Transpiler({ loader: "ts" }).scanImports(readFileSync(path, "utf8"))) if (one.path.startsWith(".") && one.kind === "import-statement") loadedWith(join(dirname(path), one.path), met);
    return met;
  }

  test("the entry loads only what it needs to speak before the catch", () => {
    const entry = join(SHIPPED, "ts/main.ts");
    const before = [...loadedWith(entry)].map((path) => relative(join(SHIPPED, "ts"), path)).sort();
    expect(before).toEqual([
      "claude-code/answers.ts", "claude-code/limits.ts", "claude-code/protocol.ts", "claude-code/serve.ts", "core/ids.ts", "core/result.ts", "core/text/json.ts", "core/text/paragraphs.ts", "core/time.ts", "core/version.ts",
      "events/event-result.ts", "events/table.ts","formats/shape.ts", "main.ts", "messages/cannot-run.ts", "messages/wording.ts", "system/bun.ts", "system/clock.ts",
    ]);
  });

  test("where the entry itself does not load there is no core, and Claude Code blocks every closed event", async () => {
    await using claude = session(planted({ "ts/claude-code/protocol.ts": () => BROKEN }));
    expect(await reported(claude, "before-shell-command")).toMatchObject({ decision: "refused", entries: [{ came: "failure" }] });
    expect(await reported(claude, "prompt-submitted")).toMatchObject({ decision: "none", entries: [{ came: "failure" }] });
  });
});
