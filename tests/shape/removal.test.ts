// What may remove a folder with what it holds: the one removal, which takes an owned folder, and nothing else in the program, the
// developer tools, the tests and the hooks module. And the test of what it refuses, which came with it and can remove nothing.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { sources } from "./sources.ts";

describe("REMOVAL", () => {
  const FILES = "payload/ts/system/files.ts";
  const REFUSES = "tests/system-files/refuses.test.ts";
  const SWAPPED = "tests/system-files/swapped.test.ts";

  /** The code of a file without its comments, which may speak of a removal. */
  const code = (whole: string): string => whole.split("\n").filter((line) => !/^\s*(\/\/|\/\*|\*)/.test(line)).join("\n");

  /**
   * Each way a file could remove a folder, other than by the one removal. What may pass is named: the system's calls come by name
   * from "node:fs" and "node:fs/promises", and of those that remove only the ones that take one file. In the program those stand
   * in the system folder alone.
   */
  function faults(files: ReadonlyMap<string, string>): readonly string[] {
    const found: string[] = [];
    for (const [path, whole] of files) {
      const text = code(whole);
      const say = (why: string): void => { found.push(`${path}: ${why}`); };
      const imports = [...text.matchAll(/(?:\b|\\n)import \{([^}]*)\} from "node:fs(?:\/promises)?";/g)];
      if ([...text.matchAll(/["'`](?:node:)?fs(?:\/\w+)?["'`]/g)].length !== imports.length) say("reaches the file calls in a way this test cannot read");
      for (const name of imports.flatMap((one) => (one[1] ?? "").split(",")).map((one) => one.trim())) {
        if (/^(?:rmSync|rmdir|rmdirSync|promises)\b/.test(name) || / as /.test(name) || (name === "rm" && path !== FILES)) say(`takes ${name}`);
        if (/^unlink/.test(name) && path.startsWith("payload/ts/") && !path.startsWith("payload/ts/system/")) say(`takes ${name} outside the system folder`);
      }
      if (path === FILES && [...text.matchAll(/\brm\b/g)].length !== 2) say("calls rm in a second place");
      if (/(?<!\bgit\()["'`](?:\/usr)?(?:\/bin\/)?rm["'`]|\$`[^`]*\brm\b|\brm\s+(?:-\S+\s+)*-\w*[rR]|\bfind\b[^\n]*\s-(?:delete|exec\s+rm)\b/.test(text)) say("starts a program that removes");
    }
    return found;
  }

  test("the one removal is the only caller of the system's, in the program, the tools, the tests and the hooks module", () => {
    const files = sources("payload/ts", "tools", "tests", ...["hooks-module"].filter((folder) => existsSync(join(ROOT, folder))));
    const text = files.get(FILES) ?? "";
    expect(text).toMatch(/\nfunction removeWhole\(path: string\): Promise<void> \{\n {2}return rm\(path, \{ recursive: true \}\);\n\}\n/);
    expect(text).toContain("export async function removeOwned(at: OwnedPath, remove: (path: string) => Promise<void> = removeWhole)");
    expect([...text.matchAll(/\bremoveWhole\b/g)].length).toBe(2);
    for (const one of ["tools/ts/sandbox.ts", "tests/sandbox.test.ts", REFUSES]) expect([...files.keys()]).toContain(one);
    // This file's cases are planted removals, and the second puts a reading of its own in the place of the system's.
    const mine = "tests/shape/removal.test.ts";
    expect(faults(new Map([...files].filter(([path]) => path !== mine)))).toEqual([`${SWAPPED}: reaches the file calls in a way this test cannot read`]);
    expect(faults(new Map([[mine, files.get(mine) ?? ""]]))).not.toEqual([]);
  });

  const HEAD = 'import { rmSync } from "node:fs";\n';
  const planted: readonly (readonly [string, string, string, string])[] = [
    ["a module's own removal", "payload/ts/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["another file of the system folder", "payload/ts/system/a.ts", 'import { rm } from "node:fs/promises";\nawait rm("a");\n', "takes rm"],
    ["a tool", "tools/ts/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["a test", "tests/a.test.ts", `import { join } from "node:path";\n${HEAD}rmSync(TMP, { recursive: true });\n`, "takes rmSync"],
    ["the hooks module", "hooks-module/register.ts", `${HEAD}rmSync("a");\n`, "takes rmSync"],
    ["a name among others over several lines", "tests/a.test.ts", 'import {\n  readFileSync,\n  rmSync, writeFileSync,\n} from "node:fs";\n', "takes rmSync"],
    ["a second call beside the one removal", FILES, 'import { rm } from "node:fs/promises";\nawait rm("a");\nawait rm("b");\n', "calls rm in a second place"],
    ["another name for it", "payload/ts/a.ts", 'import { rmSync as gone } from "node:fs";\ngone("a");\n', "takes rmSync as gone"],
    ["the call that answers later", "payload/ts/a.ts", 'import { rm } from "node:fs";\nrm("a", () => {});\n', "takes rm"],
    ["the promised calls by the first module", "payload/ts/a.ts", 'import { promises } from "node:fs";\nawait promises.rm("a");\n', "takes promises"],
    ["the whole module", "payload/ts/a.ts", 'import * as fs from "node:fs";\nfs["rm" + "Sync"]("a");\n', "cannot read"],
    ["the module as its default", "payload/ts/a.ts", 'import fs from "fs";\nfs.rmSync("a");\n', "cannot read"],
    ["the module while running", "payload/ts/a.ts", 'const fs = await import("node:fs");\nfs.rmSync("a");\n', "cannot read"],
    ["the removal of an empty folder", "payload/ts/a.ts", 'import { rmdirSync } from "node:fs";\nrmdirSync("a");\n', "takes rmdirSync"],
    ["a file removed outside the system folder", "payload/ts/operations/a.ts", 'import { unlink } from "node:fs/promises";\nawait unlink("a");\n', "takes unlink outside"],
    ["the program", "payload/ts/a.ts", 'run(["rm", "-f", "a"]);\n', "starts a program"],
    ["the program by its path", "tools/ts/a.ts", 'spawnSync("/bin/rm", ["-rf", "a"]);\n', "starts a program"],
    ["the program by Bun's shell", "tools/ts/a.ts", "await Bun.$`rm -rf a`;\n", "starts a program"],
    ["the program in a shell's text", "tests/a.test.ts", 'shell("cd a && rm -f -r b");\n', "starts a program"],
    ["a search that removes", "tests/a.test.ts", "shell(\"find . -name 'a*' -delete\");\n", "starts a program"],
  ];
  for (const [name, path, text, why] of planted) {
    test(`it finds ${name}`, () => {
      expect(faults(new Map([[path, text]])).filter((one) => one.startsWith(`${path}: `) && one.includes(why))).not.toEqual([]);
    });
  }
  test("it lets pass a file that removes one file, and words about rm", () => {
    const text = '// as `rm -rf` does\nimport { mkdirSync, unlinkSync } from "node:fs";\nimport { unlink } from "node:fs/promises";\nmkdirSync("a", { recursive: true });\nunlinkSync("b");\nshell("rm -f \\"$1\\"");\ngit("rm", "-q");\n';
    for (const path of ["payload/ts/system/a.ts", "tools/ts/a.ts", "tests/a.test.ts"]) expect(faults(new Map([[path, text]]))).toEqual([]);
  });

  /**
   * Where the program makes a folder, or turns an owned path into a path, other than by the files that prove it first. What may
   * pass is named: `files.ts` makes folders, and it and `owned.ts` alone read where an owned folder is.
   */
  function unproved(files: ReadonlyMap<string, string>): readonly string[] {
    const found: string[] = [];
    for (const [path, whole] of files) {
      if (path === FILES) continue;
      if (/\bmkd(?:ir|temp)\w*\b/.test(code(whole))) found.push(`${path}: makes a folder itself`);
      if (path !== "payload/ts/system/owned.ts" && /\bowner\s*\.\s*path\b|\.\.\.\s*(?:\w+\s*\.\s*)*names\b/.test(code(whole))) found.push(`${path}: joins an owned path by hand`);
    }
    return found;
  }
  test("in the program one file makes folders, and no other joins an owned path by hand", () => {
    const files = sources("payload/ts");
    expect(files.get(FILES)).toContain("await mkdir(path, {");
    expect(files.get("payload/ts/system/owned.ts")).toContain("join(start, ...names)");
    expect(unproved(files)).toEqual([]);
    const MAKES = "makes a folder itself";
    const JOINS = "joins an owned path by hand";
    for (const [text, why] of [
      ['import { mkdir } from "node:fs";\nawait promisify(mkdir)(folder, { recursive: true });\n', MAKES], ['import { mkdirSync } from "node:fs";\nmkdirSync("a");\n', MAKES],
      ['import { mkdtemp } from "node:fs/promises";\nawait mkdtemp("a");\n', MAKES], ["const folder = join(owner.path, name);\n", JOINS],
      ["const folder = join(at.owner.path);\n", JOINS], ["const folder = join(top, ...names);\n", JOINS], ["const folder = [top, ...gh.folder.names].join(\"/\");\n", JOINS],
    ] as const) expect(unproved(new Map([["payload/ts/system/a.ts", text]]))).toEqual([`payload/ts/system/a.ts: ${why}`]);
    expect(unproved(new Map([["payload/ts/system/a.ts", "// mkdir is not called here\nconst made = await makeFolder({ owner, names: [...others] });\n"]]))).toEqual([]);
  });

  /** What is wrong with a test that hands the removal a recorder: it must stand, and be able to remove nothing. */
  function recorderFaults(section: string, text: string): readonly string[] {
    if (!text.includes(`\ndescribe("${section}", `)) return [`§ ${section} is not there`];
    const calls = [...code(text).matchAll(/removeOwned\((?:[^()]|\([^()]*\))*\)/g)].map((one) => one[0]);
    return [
      ...(calls.length === 0 ? ["it asks the removal nothing"] : []),
      ...calls.filter((one) => !one.endsWith(", record)")).map((one) => `a call with no recorder: ${one}`),
      ...[...code(text).matchAll(/\b(?:rm|rmSync|rmdir|rmdirSync|unlink|unlinkSync|spawn|spawnSync)\(/g)].map((one) => `it can remove: ${one[0]}`),
    ];
  }
  test("the tests of what is refused stand, and hand the removal a recorder and never the system's own", () => {
    for (const [section, path] of [["REFUSES", REFUSES], ["SWAPPED", SWAPPED]] as const) expect({ section, faults: recorderFaults(section, readFileSync(join(ROOT, path), "utf8")) }).toEqual({ section, faults: [] });
    const text = readFileSync(join(ROOT, REFUSES), "utf8");
    expect(recorderFaults("REFUSES", text.replace('describe("REFUSES"', 'describe.skip("REFUSES"'))).toEqual(["§ REFUSES is not there"]);
    expect(recorderFaults("REFUSES", text.replace("removeOwned(at, record)", "removeOwned(at)"))).toEqual(["a call with no recorder: removeOwned(at)"]);
    expect(recorderFaults("REFUSES", text.replace("taken.push(path);", "rmSync(path);"))).toEqual(["it can remove: rmSync("]);
    expect(recorderFaults("REFUSES", text.replaceAll("removeOwned(", "other("))).toEqual(["it asks the removal nothing"]);
  });

  const git = (...words: readonly string[]): string => {
    const heard = spawnSync("git", words, { cwd: ROOT, encoding: "utf8" });
    expect({ words, rc: heard.status, err: heard.stderr }).toEqual({ words, rc: 0, err: "" });
    return heard.stdout;
  };
  test("the removal and the test of what it refuses came in one commit, so none holds a call of it without that test", () => {
    const first = git("log", "--diff-filter=A", "--format=%H", "--", FILES).trimEnd().split("\n").at(-1) ?? "";
    expect(first).toMatch(/^[0-9a-f]{40}$/);
    expect(git("show", `${first}:${FILES}`)).toContain("function removeOwned(");
    expect(recorderFaults("REFUSES", git("show", `${first}:${REFUSES}`))).toEqual([]);
    const earlier = git("log", "-S", "removeOwned(", "--format=%H", `${first}^`, "--", "payload/ts", "tools/ts", "tests");
    expect(earlier).toBe("");
  });
});
