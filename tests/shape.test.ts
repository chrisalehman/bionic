// What must hold of the source as text, whatever it does when it runs.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT = join(import.meta.dir, "..");

/** Every TypeScript file under the folders, by its path in the repository. */
function sources(...folders: readonly string[]): Map<string, string> {
  const found = new Map<string, string>();
  for (const folder of folders) {
    for (const name of readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" })) {
      if (name.endsWith(".ts")) found.set(`${folder}/${name}`, readFileSync(join(ROOT, folder, name), "utf8"));
    }
  }
  return found;
}

describe("REMOVAL", () => {
  const KIT = "payload/ts/kit/fs.ts";
  const REFUSAL = "tests/kit-fs.test.ts";

  /**
   * Each way a file could remove a folder with what it holds, other than by the kit's removal. What may pass is named: the
   * system's calls come by name from "node:fs", `rmSync` stands once in the kit, and `rmdirSync` takes a path and no more.
   */
  function faults(files: ReadonlyMap<string, string>): readonly string[] {
    const found: string[] = [];
    for (const [path, whole] of files) {
      const text = whole.split("\n").filter((line) => !/^\s*(\/\/|\/\*|\*)/.test(line)).join("\n");
      const say = (why: string): void => { found.push(`${path}: ${why}`); };
      const named = [...text.matchAll(/^import \{([^}]*)\} from "node:fs";$/gm)].flatMap((one) => (one[1] ?? "").split(",")).map((one) => one.trim());
      if ([...text.matchAll(/["'`](?:node:)?fs(?:\/\w+)?["'`]/g)].length !== [...text.matchAll(/^import \{[^}]*\} from "node:fs";$/gm)].length) say("reaches the file calls in a way this test cannot read");
      for (const name of named) {
        if (/^(rm|promises|rmdir)\b/.test(name) || /^\w+ as /.test(name) || (name === "rmSync" && path !== KIT)) say(`takes ${name}`);
      }
      const uses = [...text.matchAll(/\brmSync\b/g)].length;
      if (uses !== (path === KIT ? 2 : 0)) say(`names rmSync ${uses} times`);
      if (/\brmdirSync\((?!\w+\))/.test(text)) say("hands rmdirSync more than a path");
      if (/["'`](?:\/usr)?(?:\/bin\/)?rm["'`]|\$`[^`]*\brm\b/.test(text)) say("starts the program rm");
    }
    return found;
  }

  test("the kit's removal is the one caller of the system's recursive removal", () => {
    const files = sources("payload/ts", "tools/ts");
    expect(files.get(KIT)).toMatch(/\nfunction removeWhole\(path: string\): void \{\n {2}rmSync\(path, \{ recursive: true, force: true \}\);\n\}\n/);
    expect([...(files.get(KIT) ?? "").matchAll(/\bremoveWhole\b/g)].length).toBe(2);
    expect(files.has("tools/ts/fenced.ts")).toBe(true);
    expect(faults(files)).toEqual([]);
  });

  const HEAD = 'import { rmSync } from "node:fs";\n';
  const planted: readonly (readonly [string, string, string, string])[] = [
    ["a module's own rmSync", "payload/ts/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["another file of the kit", "payload/ts/kit/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["a tool", "tools/ts/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["a second call in the kit", KIT, `${HEAD}rmSync("a");\nrmSync("b");\n`, "names rmSync 3 times"],
    ["another name for it", "payload/ts/a.ts", 'import { rmSync as gone } from "node:fs";\ngone("a");\n', "takes rmSync as gone"],
    ["the call that answers later", "payload/ts/a.ts", 'import { rm } from "node:fs";\nrm("a", () => {});\n', "takes rm"],
    ["the promised calls", "payload/ts/a.ts", 'import { rm } from "node:fs/promises";\nawait rm("a");\n', "cannot read"],
    ["the promised calls by the first module", "payload/ts/a.ts", 'import { promises } from "node:fs";\nawait promises.rm("a");\n', "takes promises"],
    ["the whole module", "payload/ts/a.ts", 'import * as fs from "node:fs";\nfs["rm" + "Sync"]("a");\n', "cannot read"],
    ["the module as its default", "payload/ts/a.ts", 'import fs from "fs";\nfs.rmSync("a");\n', "cannot read"],
    ["the module while running", "payload/ts/a.ts", 'const fs = await import("node:fs");\nfs.rmSync("a");\n', "cannot read"],
    ["rmdirSync with a wish", "payload/ts/a.ts", 'import { rmdirSync } from "node:fs";\nrmdirSync("a", { recursive: true });\n', "more than a path"],
    ["the program", "payload/ts/a.ts", 'run(st, ["rm", "-rf", "a"]);\n', "starts the program rm"],
    ["the program by its path", "tools/ts/a.ts", 'spawnSync("/bin/rm", ["-rf", "a"]);\n', "starts the program rm"],
    ["the program by Bun's shell", "tools/ts/a.ts", "await Bun.$`rm -rf a`;\n", "starts the program rm"],
  ];
  for (const [name, path, text, why] of planted) {
    test(`it finds ${name}`, () => {
      expect(faults(new Map([[path, text]])).filter((one) => one.startsWith(`${path}: `) && one.includes(why))).not.toEqual([]);
    });
  }
  test("it lets pass a file that removes one file or an empty folder, and words about rm", () => {
    const text = '// as `rm -rf` does\nimport { mkdirSync, rmdirSync, unlinkSync } from "node:fs";\nmkdirSync("a", { recursive: true });\nrmdirSync(path);\nunlinkSync("b");\nst.out("rm -rf it yourself\\n");\n';
    expect(faults(new Map([["payload/ts/a.ts", text]]))).toEqual([]);
  });

  /** What is wrong with the refusal's test: it must stand, and be able to remove nothing. */
  function refusalFaults(text: string): readonly string[] {
    const block = /\ndescribe\("REFUSES", \(\) => \{\n[\s\S]*?\n\}\);\n/.exec(text)?.[0];
    if (block === undefined) return ["§ REFUSES is not there"];
    const calls = [...block.matchAll(/removeTree\((?:[^()]|\([^()]*\))*\)/g)].map((one) => one[0]);
    return [
      ...(calls.length === 0 ? ["it asks the removal nothing"] : []),
      ...calls.filter((one) => !one.endsWith(", record)")).map((one) => `a call with no recorder: ${one}`),
      ...[...block.matchAll(/\b(?:rm|rmSync|rmdirSync|unlinkSync|removeFile|removeEmpty|spawnSync)\(/g)].map((one) => `it can remove: ${one[0]}`),
    ];
  }
  test("the refusal's test stands, and hands the removal a recorder and never the system's own", () => {
    const text = readFileSync(join(ROOT, REFUSAL), "utf8");
    expect(refusalFaults(text)).toEqual([]);
    expect(refusalFaults(text.replace('describe("REFUSES"', 'describe.skip("REFUSES"'))).toEqual(["§ REFUSES is not there"]);
    expect(refusalFaults(text.replace("owner, paths, record)", "owner, paths)"))).toEqual(["a call with no recorder: removeTree(st, owner, paths)"]);
    expect(refusalFaults(text.replace("taken.push(path);", "rmSync(path);"))).toEqual(["it can remove: rmSync("]);
  });
});
