// An update of bionic: the core that is started next runs the source as it stands then, in a home where the one before it ran, and
// nothing but that source.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { cpSync, existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { BIONIC_VERSION } from "../../payload/ts/core/version.ts";
import { type HomeToSetUp, homeToSetUp, put, sessionIn } from "../support/home-to-set-up.ts";
import { answer, message } from "../support/tool-answers.ts";
import { instead, planted } from "./planted.ts";

function change(path: string, from: string, to: string): void {
  const text = readFileSync(path, "utf8");
  if (!text.includes(from)) throw new Error(`${path} does not hold ${from}`);
  writeFileSync(path, text.replace(from, () => to));
}
/** What the next session in this home is served of two sources: a small one, and one that is large enough for Bun to keep where it may. */
async function served(one: HomeToSetUp): Promise<readonly [version: string, tool: string | undefined]> {
  await using claude = sessionIn(one);
  return [(await answer(claude, "setup_version"))[0], (await claude.tools()).find(({ name }) => name.endsWith("__setup_list"))?.description];
}
const LISTS = "Lists the items of setup.";
const VERSION = "ts/core/version.ts";
const says = ({ plugin }: HomeToSetUp, version: string): string => message("setup-version", { version, folder: plugin });

describe("UPDATED", () => {
  test("a line of the source that was changed is served by the core started next, where the one before it ran in the same home", async () => {
    const one = homeToSetUp(planted({}));
    for (const _ of ["once", "again"]) expect(await served(one)).toEqual([says(one, BIONIC_VERSION), `${LISTS} It changes nothing.`]);

    change(join(one.plugin, VERSION), `"${BIONIC_VERSION}"`, '"9.8.7"');
    change(join(one.plugin, "ts/tool-calls/table.ts"), LISTS, "Lists every item of setup.");
    expect(await served(one)).toEqual([says(one, "9.8.7"), "Lists every item of setup. It changes nothing."]);
    change(join(one.plugin, VERSION), '"9.8.7"', `"${BIONIC_VERSION}"`);
    expect((await served(one))[0]).toBe(says(one, BIONIC_VERSION));
    // Bun keeps its copies there by itself, and the plugin's declaration says it may not.
    expect(existsSync(join(one.home, "Library/Caches/bun"))).toBe(false);
  });

  test("a core that runs goes on as it was started until the next one starts", async () => {
    const one = homeToSetUp(planted({}));
    await using claude = sessionIn(one);
    const before = await answer(claude, "setup_version");
    change(join(one.plugin, VERSION), `"${BIONIC_VERSION}"`, '"9.8.7"');
    expect(await answer(claude, "setup_version")).toEqual(before);
    expect((await served(one))[0]).toBe(says(one, "9.8.7"));
  });

  test("nothing that lies in the project or the home for Bun to start with is run", async () => {
    const one = homeToSetUp(planted({}));
    const before = await served(one);
    for (const folder of [one.project, one.home]) {
      for (const [path, text] of [["bunfig.toml", 'preload = ["./first.ts"]\n'], ["first.ts", "process.exit(7);\n"], [".env", "BUN_OPTIONS=--preload=./first.ts\n"]] as const) put(join(folder, path), text);
    }
    expect(await served(one)).toEqual(before);
  });

  test("a declaration that starts a copy of the source goes on serving the copy, which this test tells from the source", async () => {
    const one = homeToSetUp(planted({ ".claude-plugin/plugin.json": instead("/ts/main.ts", "/kept/main.ts") }));
    cpSync(join(one.plugin, "ts"), join(one.plugin, "kept"), { recursive: true });
    change(join(one.plugin, VERSION), `"${BIONIC_VERSION}"`, '"9.8.7"');
    expect((await served(one))[0]).toBe(says(one, BIONIC_VERSION));
  });
});
