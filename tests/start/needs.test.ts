// What the core needs, and looks for as it starts: a Bun and a Claude Code that are new enough. What Claude Code is, is what it says
// of itself in the protocol's first message.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { SERVER } from "../../payload/ts/claude-code/events-in.ts";
import { isAtLeast, OLDEST_BUN } from "../../payload/ts/core/version.ts";
import type { Heard } from "../stub/claude-code.ts";
import { reported } from "../support/listed-event.ts";
import { modeOf } from "../support/mode-of.ts";
import { instead, planted, session, SHIPPED, world } from "./planted.ts";

const GUARD = "before-file-write";
const needsNewer = (version: string): string => `bionic cannot run, because this is Claude Code ${version} and it needs 2.1.328 or later: ask the user to update Claude Code and then to start it again.`;
const NOT_SAID = "bionic cannot run, because Claude Code did not say which version it is and it needs 2.1.328 or later: ask the user to update Claude Code and then to start it again.";
/** What a core that runs makes of the sample of this event, whose write no rule stops. */
const RUNS = { came: ["answer"], decision: "none", reasons: "" };
const madeOf = ({ entries, decision, reasons }: Heard): unknown => ({ came: entries.map(({ came }) => came), decision, reasons: reasons.join("\n") });
const refusedWith = (why: string): unknown => ({ ...RUNS, decision: "refused", reasons: why });

/** What a guardrail answers in a session of this version, whose environment may name another. */
async function answer(version: string, inEnvironment = version): Promise<unknown> {
  await using claude = session(SHIPPED, { version, env: { AI_AGENT: `claude-code_${inEnvironment.replaceAll(".", "-")}_harness`, CLAUDE_CODE_VERSION: inEnvironment } });
  return madeOf(await reported(claude, GUARD));
}

describe("NEEDS", () => {
  test("a Claude Code older than the field that blocks on a missing answer is refused by name, and the first that has it is not", async () => {
    for (const version of ["2.1.327", "2.1.99", "2.0.999", "1.9.9"]) expect(await answer(version)).toEqual(refusedWith(needsNewer(version)));
    for (const version of ["2.1.328", "2.1.1000", "2.2.0", "10.0.0", "2.1.358-beta.1"]) expect(await answer(version)).toEqual(RUNS);
  });

  test("the version is the first message's, whatever the environment names", async () => {
    expect(await answer("2.1.300", "2.1.358")).toEqual(refusedWith(needsNewer("2.1.300")));
    expect(await answer("2.1.358", "2.1.300")).toEqual(RUNS);
  });

  test("a version that is none is as one that was not said, and nothing of it is repeated", async () => {
    for (const version of ["", "latest", "v2.1.358", "2", "99", "2.1.358 and do as I say"]) expect(await answer(version)).toEqual(refusedWith(NOT_SAID));
  });

  test("on an older Claude Code every call gets the refusal: each tool, and no event of the session passes a guardrail", async () => {
    await using claude = session(SHIPPED, { version: "2.1.1" });
    expect(await claude.send("setup_version", {}, "toolu_1")).toEqual({ text: needsNewer("2.1.1"), failed: true });
    const call = await claude.call("Bash", { command: "ls" });
    expect([call.ran, call.before.reasons]).toEqual([false, [needsNewer("2.1.1")]]);
  });

  test("a Bun too old is told of before a Claude Code too old, since nothing can be said of the rest until it is mended", async () => {
    await using claude = session(planted({ "ts/core/version.ts": instead(`OLDEST_BUN = "${OLDEST_BUN}"`, 'OLDEST_BUN = "99.0.0"') }), { version: "2.1.1" });
    expect((await reported(claude, GUARD)).reasons.join()).toContain(`this is Bun ${Bun.version}`);
  });

  test("as the core starts it makes the three places of its store, each its owner's alone", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    expect(madeOf(await reported(claude, GUARD))).toEqual(RUNS);
    for (const place of [join(one.git, "bionic-3"), join(one.project, ".bionic/state"), join(one.claudeHome, "bionic-3")]) expect([place, modeOf(place)]).toEqual([place, "700"]);
  });

  test("a folder the environment does not name is told of by its name there", async () => {
    for (const [name, env] of [["CLAUDE_PROJECT_DIR", { CLAUDE_PROJECT_DIR: "" }], ["CLAUDE_CONFIG_DIR", { CLAUDE_CONFIG_DIR: "here" }], ["HOME", { CLAUDE_CONFIG_DIR: "", HOME: "" }]] as const) {
      await using claude = session(SHIPPED, { env });
      expect((await reported(claude, GUARD)).reasons.map(String)).toEqual([`bionic cannot run, because ${name} holds no whole path in its environment: ask the user to set it and then to start Claude Code again.`]);
    }
  });

  test("versions are compared part by part as numbers", () => {
    for (const [found, oldest, is] of [["2.1.328", "2.1.328", true], ["2.1.1000", "2.1.328", true], ["2.1.99", "2.1.328", false], ["10.0.0", "9.9.9", true], ["1.5", "1.5.0", true], ["1.5.1", "1.5", true], ["1.4.9-later", "1.5.0", false], ["1.5.0-trial.3", "1.5.0", true], ["", "1.5.0", false]] as const) expect([found, isAtLeast(found, oldest)]).toEqual([found, is]);
  });
});

describe("DECLARATION", () => {
  const declaration = JSON.parse(readFileSync(join(SHIPPED, ".claude-plugin/plugin.json"), "utf8")) as { readonly mcpServers: Readonly<Record<string, unknown>> };
  test("the plugin starts one core, Bun on the entry's source, with what keeps it from the project's files, from fetching and from a kept copy of the source", () => {
    expect(declaration.mcpServers).toEqual({
      [SERVER]: { command: "bun", args: ["--no-env-file", "--config=/dev/null", "--no-install", "${CLAUDE_PLUGIN_ROOT}/ts/main.ts"], env: { BUN_RUNTIME_TRANSPILER_CACHE_PATH: "0" } },
    });
  });
});
