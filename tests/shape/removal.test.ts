// What may remove a folder with what it holds: the one removal, which takes an owned folder, and nothing else in the program, the
// developer tools, the tests and the hooks module. And the test of what it refuses, which came with it and can remove nothing.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { code, fileCalls, sources, UNREAD } from "./sources.ts";

describe("REMOVAL", () => {
  const FILES = "payload/ts/system/files.ts";
  const REFUSES = "tests/system-files/refuses.test.ts";
  const SWAPPED = "tests/system-files/swapped.test.ts";
  /** A text that starts a program which removes. */
  const REMOVES = /(?<!\bgit\()["'`](?:\/usr)?(?:\/bin\/)?rm["'`]|\$`[^`]*\brm\b|\brm\s+(?:-\S+\s+)*-\w*[rR]|\bfind\b[^\n]*\s-(?:delete|exec\s+rm)\b/;
  /** A call that makes a folder. */
  const MAKES_FOLDER = /\bmkd(?:ir|temp)\w*\b/;

  /**
   * The files that read a shell command and so hold `rm` and `mkdir` as words of one. Those words alone are let pass in them: each is
   * held to start nothing itself, by all it takes from outside the modules that only think, as its imports have it.
   */
  const READERS: ReadonlyMap<string, readonly string[]> = new Map([
    // Its table says what each program does to files.
    ["payload/ts/domain/shell-command/files-touched.ts", []],
    // Its cases are commands, each given to that module as a text.
    ["tests/domain/shell-command/files-touched.test.ts", ['"../../preload.ts"', '{ describe, expect, test } from "bun:test"', '{ readFileSync } from "node:fs"', '{ join } from "node:path"', '{ ROOT } from "../../../tools/ts/sandbox.ts"', '{ code, sources } from "../../shape/sources.ts"', '{ some } from "../../support/seeded.ts"']],
    // Its inputs are commands that the shell's own reader and the new one are asked about, and the helper it takes is what starts the shell.
    ["tests/compare/command.test.ts", ['"../preload.ts"', '{ describe, expect, test } from "bun:test"', '{ fileAt, filesAt, FINAL_BUILD } from "../../tools/ts/recorded.ts"', '{ some } from "../support/seeded.ts"', '{ shellAnswers } from "./tool.ts"']],
  ]);
  /** From where a file of the domain, or its test, takes what reads no file and starts nothing. */
  const THINKS = /from "(?:\.\/[\w-]+\.ts|(?:\.\.\/)+(?:payload\/ts\/)?(?:core|domain)\/[\w/-]+\.ts)"$/;
  /** What is wrong with a file that reads commands: a way by which it could start a program itself, or that it need not be named here. */
  function readerFaults(path: string, text: string): readonly string[] {
    const taken = [...text.matchAll(/^(?:import|export)\s+((?:[^;"'`]*?\bfrom\s+)?["'][^"']+["']);$/gm)].map(([, one = ""]) => one);
    const helpers = READERS.get(path) ?? [];
    const asked = /\bconst ASK = `([^`]*)`/.exec(text)?.[1];
    return [
      ...(REMOVES.test(text) ? [] : ["holds no such word, so it need not be named"]),
      ...taken.filter((one) => !helpers.includes(one) && !(THINKS.test(one) && !/"\.\/tool\.ts"$/.test(one))).map((one) => `takes ${one}`),
      ...([...text.matchAll(/\bimport\b|\bfrom\s+["'`]/g)].length === taken.reduce((all, one) => all + (/\bfrom\b/.test(one) ? 2 : 1), 0) ? [] : ["takes a module in a way this test cannot read"]),
      ...[...text.matchAll(/\bBun\b(?!\.deepEquals\()|\bglobalThis\b|\brequire\b|\bprocess\b|(?<!\.)\b(?:spawn|exec|execFile|fork)(?:Sync)?\(/g)].map(([one]) => `may start a program by ${one}`),
      // What the shell runs for each command stands in this one text, and its words are no words of a command that is only read.
      ...(helpers.some((one) => one.endsWith('"./tool.ts"')) && asked === undefined ? ["hands the shell a text this test cannot find"] : []),
      ...(asked !== undefined && /\b(?:rm|rmdir|unlink|mv|find|mk\w+)\b/.test(asked) ? ["hands the shell a text that removes"] : []),
    ];
  }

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
      const { names, readable } = fileCalls(text);
      if (!readable) say(UNREAD);
      for (const name of names) {
        if (/^(?:rmSync|rmdir|rmdirSync|promises)\b/.test(name) || / as /.test(name) || (name === "rm" && path !== FILES)) say(`takes ${name}`);
        if (/^unlink/.test(name) && path.startsWith("payload/ts/") && !path.startsWith("payload/ts/system/")) say(`takes ${name} outside the system folder`);
      }
      if (path === FILES && [...text.matchAll(/\brm\b/g)].length !== 2) say("calls rm in a second place");
      if (READERS.has(path)) readerFaults(path, text).forEach(say);
      else if (REMOVES.test(text)) say("starts a program that removes");
    }
    return found;
  }

  test("the one removal is the only caller of the system's, in the program, the tools, the tests and the hooks module", () => {
    const files = sources("payload/ts", "tools", "tests", ...["hooks-module"].filter((folder) => existsSync(join(ROOT, folder))));
    const text = files.get(FILES) ?? "";
    expect(text).toMatch(/\nfunction removeWhole\(path: string\): Promise<void> \{\n {2}return rm\(path, \{ recursive: true \}\);\n\}\n/);
    expect(text).toContain("export async function removeOwned(at: OwnedPath, remove: (path: string) => Promise<void> = removeWhole)");
    expect([...text.matchAll(/\bremoveWhole\b/g)].length).toBe(2);
    for (const one of ["tools/ts/sandbox.ts", "tests/sandbox.test.ts", REFUSES, ...READERS.keys()]) expect([...files.keys()]).toContain(one);
    // This file's cases are planted removals, and the second puts a reading of its own in the place of the system's.
    const mine = "tests/shape/removal.test.ts";
    expect(faults(new Map([...files].filter(([path]) => path !== mine)))).toEqual([`${SWAPPED}: ${UNREAD}`]);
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
  /** The files that read commands, as they are. */
  const [[MODULE = "", CASES = "", COMPARED = ""], READ] = [[...READERS.keys()], sources("payload/ts/domain/shell-command", "tests/domain/shell-command", "tests/compare")];
  for (const [name, path, change, why] of [
    ["the same words in another file of that module", "payload/ts/domain/shell-command/kinds.ts", (text: string) => text, "starts a program"],
    ["the same words in another test", "tests/domain/shell-command/other.test.ts", (text: string) => text, "starts a program"],
    ["a module that reads commands and takes what starts one", MODULE, (text: string) => `import { spawnSync } from "node:child_process";\n${text}`, 'takes { spawnSync } from "node:child_process"'],
    ["one that takes it behind another statement", MODULE, (text: string) => `const a = 1; import { spawnSync } from "node:child_process";\n${text}`, "cannot read"],
    ["one that takes it while running", MODULE, (text: string) => `${text}(await import("node:child_process")).spawnSync("rm");\n`, "cannot read"],
    ["one that hands on what starts one", MODULE, (text: string) => `export { spawnSync } from "node:child_process";\n${text}`, "takes { spawnSync }"],
    ["one that takes a part of the program that acts", MODULE, (text: string) => `import { removeOwned } from "../../system/files.ts";\n${text}`, "takes { removeOwned }"],
    ["a test of them that starts one", CASES, (text: string) => `${text}Bun.spawnSync(["rm", "-rf", "a"]);\n`, "by Bun"],
    ["a test of them that starts one by Bun's shell", CASES, (text: string) => `${text}await Bun.$\`rm -rf a\`;\n`, "by Bun"],
    ["a test of them that calls one", CASES, (text: string) => `${text}spawn("rm", ["a"]);\n`, "by spawn("],
    ["a test of them that takes more of a helper", CASES, (text: string) => text.replace("{ ROOT } from", "{ ROOT, startSandboxed } from"), "takes { ROOT, startSandboxed }"],
    ["a comparison that starts one", COMPARED, (text: string) => `import { spawn } from "node:child_process";\n${text}`, "takes { spawn }"],
    ["a comparison that takes more of its helper", COMPARED, (text: string) => text.replace("{ shellAnswers } from", "{ comparison, shellAnswers } from"), "takes { comparison, shellAnswers }"],
    ["a comparison whose shell removes", COMPARED, (text: string) => text.replace("HOME=/h\n", 'HOME=/h; rm "$1"\n'), "hands the shell a text that removes"],
    ["a comparison whose text for the shell has another name", COMPARED, (text: string) => text.replace("const ASK = ", "const ASKED = "), "cannot find"],
    ["a file named though it holds no such word", MODULE, () => "export const a = 1;\n", "need not be named"],
  ] as const) {
    test(`it finds ${name}`, () => {
      const was = READ.get(READERS.has(path) ? path : MODULE) ?? "";
      expect(faults(new Map([[path, was]])).length).toBe(READERS.has(path) ? 0 : 1);
      expect(faults(new Map([[path, change(was)]])).filter((one) => one.startsWith(`${path}: `) && one.includes(why)).length).toBe(1);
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
      if (MAKES_FOLDER.test(code(whole)) && !READERS.has(path)) found.push(`${path}: makes a folder itself`);
      if (path !== "payload/ts/system/owned.ts" && /\bowner\s*\.\s*path\b|\.\.\.\s*(?:\w+\s*\.\s*)*names\b/.test(code(whole))) found.push(`${path}: joins an owned path by hand`);
    }
    return found;
  }
  test("in the program one file makes folders, and no other joins an owned path by hand", () => {
    const files = sources("payload/ts");
    expect(files.get(FILES)).toContain("await mkdir(path, {");
    expect(files.get("payload/ts/system/owned.ts")).toContain("join(start, ...names)");
    expect(unproved(files)).toEqual([]);
    const readers = [...files].filter(([path]) => READERS.has(path));
    expect(readers.map(([, text]) => MAKES_FOLDER.test(code(text)))).toEqual([true]);
    for (const [, text] of readers) expect(unproved(new Map([["payload/ts/domain/other.ts", text]]))).toEqual(["payload/ts/domain/other.ts: makes a folder itself"]);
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
