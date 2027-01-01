// Which programs the core can start at all: those of one closed list, by one function. Its own reading, matching and rewriting of text
// it does itself.
import "../preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { OwningFolder } from "../../payload/ts/core/ids.ts";
import { askHost, COMMANDS } from "../../payload/ts/system/gh.ts";
import { ownIds, readProcesses } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import { start } from "../../payload/ts/system/start.ts";
import { sources } from "../shape/sources.ts";
import { ghStandIn } from "../support/gh-stand-in.ts";

const START = "payload/ts/system/start.ts";
const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "tools-")));
const PATH = process.env["PATH"];
afterEach(() => { process.env["PATH"] = PATH; });

/** A way to start a process, in any file but the one that does. The translated program's own kit is left out: the core has no part in its starts. */
const STARTS = /["'`](?:node:)?(?:child_process|cluster|worker_threads)["'`]|\bbun:ffi\b|\bBun\s*\.\s*(?:spawn\w*|\$)|["'`]bun["'`]|\.execve\b/;
/** The programs the one function can be made to start: each place a program stands in it. */
const programs = (text: string): readonly string[] => [...text.matchAll(/\bat: ([^,;}]+)[,;}]/g)].map(([, one = ""]) => one.trim()).filter((one) => one !== "string");

function faults(files: ReadonlyMap<string, string>): readonly string[] {
  const found = [...files].filter(([path, text]) => path !== START && !path.startsWith("payload/ts/kit/") && STARTS.test(text)).map(([path]) => `${path}: starts a process of its own`);
  const one = files.get(START) ?? "";
  const places = [...one.matchAll(/\bspawn\w*/g)].length;
  if (!one.includes('\nimport { spawn } from "node:child_process";\n') || places !== 2 || [...one.matchAll(new RegExp(STARTS, "g"))].length !== 1) found.push(`${START}: starts a process in more than its one place`);
  for (const program of programs(one)) if (!['"git"', '"/bin/ps"', "program.gh"].includes(program)) found.push(`${START}: can start ${program}`);
  return found;
}

describe("TOOLS", () => {
  test("one function can start a process, and the programs it can start are git, gh and the system's list of processes", () => {
    const files = sources("payload/ts");
    expect(faults(files)).toEqual([]);
    const text = files.get(START) ?? "";
    expect(programs(text)).toEqual(['"/bin/ps"', '"git"', "program.gh"]);

    const planted: readonly (readonly [string, string, string])[] = [
      ["payload/ts/events/a.ts", 'import { spawnSync } from "node:child_process";\nspawnSync("grep", ["a"]);\n', "payload/ts/events/a.ts: starts a process of its own"],
      ["payload/ts/system/a.ts", 'import { execFile } from "child_process";\n', "payload/ts/system/a.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", "export const a = Bun.spawn;\n", "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", "export const a = await Bun.$`grep a`;\n", "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'import { spawn } from "bun";\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/a.ts", 'process.execve("/usr/bin/sed");\n', "payload/ts/system/a.ts: starts a process of its own"],
      [START, `${text}\nspawn("grep", []);\n`, `${START}: starts a process in more than its one place`],
      [START, text.replace('{ at: "git"', '{ at: "grep"'), `${START}: can start "grep"`],
      [START, text.replace('{ at: "git"', "{ at: words[0]"), `${START}: can start words[0]`],
    ];
    for (const [path, breach, why] of planted) {
      expect(breach).not.toBe(text);
      expect(faults(new Map([...files, [path, breach]]))).toEqual([why]);
    }
  });

  test("with every other tool planted on the path, all that the core starts today runs, and none of them does", async () => {
    const [bin, witnesses] = [fresh(), fresh()];
    for (const tool of ["awk", "sed", "grep", "tr", "jq", "perl", "ps", "cat", "sh", "gh"]) writeFileSync(join(bin, tool), `#!/bin/sh\n: > '${witnesses}/${tool}'\n`, { mode: 0o755 });
    process.env["PATH"] = `${bin}:${PATH}`;
    const home = fresh();
    const folder = { owner: JSON.parse(JSON.stringify({ kind: "test", path: home })) as OwningFolder, names: [] };
    const { program } = ghStandIn([{ to: ["pr", "list"], out: "[]" }]);

    expect(await askHost({ program, folder, account: null }, COMMANDS.findPullRequest({ host: "host.invalid", owner: "a", name: "b" }, { head: "c", base: "main" }), deadlineIn(20_000))).toEqual({ ok: true, value: null });
    const { core, host } = ownIds();
    const listed = await readProcesses([core, host], deadlineIn(20_000));
    expect(listed.ok && [...listed.value.keys()].sort()).toEqual([core, host].sort());
    const git = await start("git", ["--version"], { folder: home, deadline: deadlineIn(20_000) });
    expect(git.ok && git.value.out.toString()).toStartWith("git version ");
    expect(readdirSync(witnesses)).toEqual([]);

    // The planted ones can be seen: one asked for by its name is the planted one.
    spawnSync("grep", ["a"], { env: { PATH: process.env["PATH"] } });
    expect(readdirSync(witnesses)).toEqual(["grep"]);
  });
});

describe("START", () => {
  const script = (text: string): string => {
    const path = join(fresh(), "program");
    writeFileSync(path, `#!/bin/sh\n${text}\n`, { mode: 0o755 });
    return path;
  };
  const run = (gh: string, folder = fresh(), words: readonly string[] = []): ReturnType<typeof start> => start({ gh, tokens: "environment" }, words, { folder, deadline: deadlineIn(20_000) });

  test("it gives the code, every byte of the output and the words of the error, and each argument arrives as it was", async () => {
    const words = ["two words", "", "$HOME `a` 'b' \"c\"", "-n", "é\n"];
    const ran = await run(script("printf '%s|' \"$@\"; printf 'why\\n' >&2; exit 3"), fresh(), words);
    expect(ran.ok && { ...ran.value, out: ran.value.out.toString() }).toEqual({ code: 3, out: words.map((word) => `${word}|`).join(""), err: "why\n" });

    const long = await run(script("head -c 3000000 /dev/zero; printf '\\377'"));
    expect(long.ok && [long.value.out.length, long.value.out.at(-1)]).toEqual([3_000_001, 255]);
    const quiet = await run(script("cat; pwd"), "/");
    expect(quiet.ok && quiet.value.out.toString()).toBe("/\n");
  });

  test("a start that fails says why", async () => {
    const program = script("kill -9 $$");
    expect(await run(join(fresh(), "none"))).toEqual({ ok: false, error: { why: "no-program" } });
    expect(await run(program, join(fresh(), "none"))).toEqual({ ok: false, error: { why: "no-folder" } });
    expect(await run(fresh())).toEqual({ ok: false, error: { why: "not-started", code: "EACCES" } });
    expect(await run(program)).toEqual({ ok: false, error: { why: "killed", signal: "SIGKILL" } });
    expect(await run(program, fresh(), ["a\0b"])).toEqual({ ok: false, error: { why: "not-started", code: "ERR_INVALID_ARG_VALUE" } });
  });

  test("it is handed the closed list of names and no other, and a program is looked for in no folder that is not whole", async () => {
    process.env["BIONIC_TEST_SECRET"] = "a";
    process.env["GIT_DIR"] = "/elsewhere";
    try {
      const folder = fresh();
      const planted = join(folder, "planted");
      for (const name of ["git", "env"]) writeFileSync(join(folder, name), `#!/bin/sh\n: > '${planted}'\n`, { mode: 0o755 });
      process.env["PATH"] = `.::./:${PATH}`;
      const git = await start("git", ["--version"], { folder, deadline: deadlineIn(20_000) });
      expect(git.ok && git.value.out.toString()).toStartWith("git version ");
      const ran = await run(script("env"), folder);
      const names = ran.ok ? ran.value.out.toString().split("\n").map((line) => String(line.split("=")[0])) : [];
      expect(existsSync(planted)).toBe(false);
      expect(names).toContain("HOME");
      expect(names).toContain("GH_PROMPT_DISABLED");
      expect(names.filter((name) => /^GIT_|^BIONIC_/.test(name))).toEqual([]);
    } finally {
      delete process.env["BIONIC_TEST_SECRET"];
      delete process.env["GIT_DIR"];
    }
  });
});
