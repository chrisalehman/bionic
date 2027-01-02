// Which programs the core can start at all: those of one closed list, by one function. Its own reading, matching and rewriting of text
// it does itself.
import "../preload.ts";
import { afterEach, describe, expect, expectTypeOf, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, realpathSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { RawText } from "../../payload/ts/core/calls.ts";
import type { MaskedText } from "../../payload/ts/core/mask.ts";
import { failed } from "../../payload/ts/core/result.ts";
import type { FactValue } from "../../payload/ts/core/rule.ts";
import { askHost, COMMANDS, type GhCommand, type NotAnswered } from "../../payload/ts/system/gh.ts";
import { COMMANDS as GIT } from "../../payload/ts/system/git.ts";
import { homeStore } from "../../payload/ts/system/owned.ts";
import { memoryInUse } from "../../payload/ts/system/load.ts";
import { ownIds, readProcesses, type Unlisted } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import { type Ran, start } from "../../payload/ts/system/start.ts";
import { sources } from "../shape/sources.ts";
import { ghStandIn } from "../support/gh-stand-in.ts";
import { codeHost, git } from "../support/host.ts";

const START = "payload/ts/system/start.ts";
const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "tools-")));
const PATH = process.env["PATH"];
afterEach(() => {
  process.env["PATH"] = PATH;
  delete process.env["CLAUDE_PROJECT_DIR"];
});

/**
 * A way to start a process, in any file but the one that does. The word "bun" is one only where a module is taken by it, since a command
 * that is read may name that program. So that no module is taken unseen, one that is taken while running must be a plain text, and
 * all that is asked of `Bun` must be asked by its name.
 */
const GAP = String.raw`(?:\s|\/\*[^]*?\*\/)*`;
const PLAIN = String.raw`\(\s*(?:"[^"]*"|'[^']*')\s*[),]`;
const STARTS = new RegExp([
  String.raw`["'\`](?:node:)?(?:child_process|cluster|worker_threads)["'\`]`, String.raw`\bbun:ffi\b`, String.raw`\.execve\b`,
  String.raw`\b(?:from|import|require)\b${GAP}\(?${GAP}["'\`]bun["'\`]`, String.raw`\bimport\s*(?!${PLAIN})\(`, String.raw`\brequire\s*(?!${PLAIN})[(.,;)\]]`, String.raw`\b(?:createRequire|getBuiltinModule)\b`,
  String.raw`\bBun\s*(?:\?\s*)?\.\s*(?:spawn\w*|\$)`, String.raw`\bBun\s*(?:\?\s*\.\s*)?\[`, String.raw`[=(,:]\s*Bun\s*[;,)}\n]`,
].join("|"));
/** The programs the one function can be made to start: each place a program stands in it. */
const programs = (text: string): readonly string[] => [...text.matchAll(/\bat: ([^,;}]+)[,;}]/g)].map(([, one = ""]) => one.trim()).filter((one) => one !== "string");

function faults(files: ReadonlyMap<string, string>): readonly string[] {
  const found = [...files].filter(([path, text]) => path !== START && STARTS.test(text)).map(([path]) => `${path}: starts a process of its own`);
  const one = files.get(START) ?? "";
  const places = [...one.matchAll(/\bspawn\w*/g)].length;
  if (!one.includes('\nimport { spawn } from "node:child_process";\n') || places !== 2 || [...one.matchAll(new RegExp(STARTS, "g"))].length !== 1) found.push(`${START}: starts a process in more than its one place`);
  for (const program of programs(one)) if (!['"git"', '"/bin/ps"', '"/usr/bin/memory_pressure"', "program.gh", "program.model"].includes(program)) found.push(`${START}: can start ${program}`);
  return found;
}

describe("TOOLS", () => {
  test("one function can start a process, and the programs it can start are git, gh, the one that asks a fresh model, the system's list of processes and its word on the memory", () => {
    const files = sources("payload/ts");
    expect(faults(files)).toEqual([]);
    const text = files.get(START) ?? "";
    expect(programs(text)).toEqual(['"/bin/ps"', '"/usr/bin/memory_pressure"', '"git"', "program.model", "program.gh"]);

    const planted: readonly (readonly [string, string, string])[] = [
      ["payload/ts/events/a.ts", 'import { spawnSync } from "node:child_process";\nspawnSync("grep", ["a"]);\n', "payload/ts/events/a.ts: starts a process of its own"],
      ["payload/ts/system/a.ts", 'import { execFile } from "child_process";\n', "payload/ts/system/a.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", "export const a = Bun.spawn;\n", "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", "export const a = await Bun.$`grep a`;\n", "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'import { spawn } from "bun";\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'import "bun";\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'import { spawn } from /* the runtime */ "bun";\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const { spawn } = await import("bun");\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const { spawn } = require("bun");\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const m = "bun";\nconst { spawn } = await import(m);\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const { spawn } = await import("b" + "un");\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", "const { spawn } = await import(`b${'un'}`);\n", "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const m = "bun";\nconst { spawn } = require(m);\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const take = require;\ntake("b" + "un");\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'import { createRequire } from "node:module";\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'const { spawn } = process.getBuiltinModule("bun");\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'Bun.spawnSync(["grep", "a"]);\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'Bun?.spawn(["grep", "a"]);\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", 'Bun["spawn"](["grep", "a"]);\n', "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/b.ts", "const { spawn } = Bun;\n", "payload/ts/system/b.ts: starts a process of its own"],
      ["payload/ts/system/a.ts", 'process.execve("/usr/bin/sed");\n', "payload/ts/system/a.ts: starts a process of its own"],
      [START, `${text}\nspawn("grep", []);\n`, `${START}: starts a process in more than its one place`],
      [START, text.replace('{ at: "git"', '{ at: "grep"'), `${START}: can start "grep"`],
      [START, text.replace('{ at: "git"', "{ at: words[0]"), `${START}: can start words[0]`],
    ];
    for (const [path, breach, why] of planted) {
      expect(breach).not.toBe(text);
      expect(faults(new Map([...files, [path, breach]]))).toEqual([why]);
    }
    for (const text of ['export const ELSEWHERE = [["bun", ["--cwd"]], ["pnpm", ["-C"]]];\n', 'export const builds = (name: string): boolean => name !== "bun";\n', 'await import("./program.ts");\nexport const at = Bun.stringWidth("a");\n']) {
      expect(faults(new Map([...files, ["payload/ts/system/b.ts", text]]))).toEqual([]);
    }
  });

  test("with every other tool planted on the path, all that the core starts today runs, and none of them does", async () => {
    const [bin, witnesses] = [fresh(), fresh()];
    for (const tool of ["awk", "sed", "grep", "tr", "jq", "perl", "ps", "memory_pressure", "cat", "sh", "gh"]) writeFileSync(join(bin, tool), `#!/bin/sh\n: > '${witnesses}/${tool}'\n`, { mode: 0o755 });
    process.env["PATH"] = `${bin}:${PATH}`;
    const home = fresh();
    writeFileSync(join(home, ".claude.json"), "{}");
    const store = homeStore(home);
    if (!store.ok) throw new Error(`no store: ${store.error.why}`);
    const folder = { owner: store.value, names: [] };
    const { program } = ghStandIn([{ to: ["pr", "list"], out: "[]" }]);

    expect(await askHost({ program, folder, account: null }, COMMANDS.findPullRequest({ host: "host.invalid", owner: "a", name: "b" }, { head: "c", base: "main" }), deadlineIn(20_000))).toEqual({ ok: true, value: null });
    const { core, host } = ownIds();
    const listed = await readProcesses([core, host], deadlineIn(20_000));
    expect(listed.ok && [...listed.value.keys()].sort()).toEqual([core, host].sort());
    const ran = await start("git", ["--version"], { folder: home, deadline: deadlineIn(20_000) });
    expect(ran.ok && ran.value.out.raw).toStartWith("git version ");
    expect(await memoryInUse(deadlineIn(20_000))).toBeNumber();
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

  test("it gives the code, the whole output and the words of the error, and each argument arrives as it was", async () => {
    const words = ["two words", "", "$HOME `a` 'b' \"c\"", "-n", "é\n"];
    const ran = await run(script("printf '%s|' \"$@\"; printf 'why\\n' >&2; exit 3"), fresh(), words);
    expect(ran).toEqual({ ok: true, value: { code: 3, out: { raw: words.map((word) => `${word}|`).join("") }, err: { raw: "why\n" } } });

    const long = await run(script("head -c 3000000 /dev/zero; printf '\\377'"));
    expect(long.ok && [long.value.out.raw.length, long.value.out.raw.at(-1)]).toEqual([3_000_001, "\ufffd"]);
    const quiet = await run(script("cat; pwd"), "/");
    expect(quiet.ok && quiet.value.out.raw).toBe("/\n");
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
      const found = await start("git", ["--version"], { folder, deadline: deadlineIn(20_000) });
      expect(found.ok && found.value.out.raw).toStartWith("git version ");
      const ran = await run(script("env"), folder);
      const names = ran.ok ? ran.value.out.raw.split("\n").map((line) => String(line.split("=")[0])) : [];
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

describe("PRINTED", () => {
  test("what a program printed is raw text wherever it is handed on, and no fact, kept text or wording takes it", () => {
    expectTypeOf<Ran>().toEqualTypeOf<{ readonly code: number; readonly out: RawText; readonly err: RawText }>();
    expectTypeOf<Parameters<GhCommand<unknown>["reads"]>>().toEqualTypeOf<[out: RawText]>();
    expectTypeOf<Extract<NotAnswered | Unlisted, { readonly said: unknown }>["said"]>().toEqualTypeOf<RawText>();
    // Were it a string again, each of these would compile the other way.
    expectTypeOf<string>().toExtend<FactValue>();
    expectTypeOf<Ran["out"] | Ran["err"]>().not.toExtend<FactValue>();
    expectTypeOf<Ran["out"] | Ran["err"]>().not.toExtend<string>();
  });

  test("what the host and its readers are given in words is masked text, and text as it was written is refused by type", () => {
    type Opened = Parameters<typeof COMMANDS.openPullRequest>[1];
    expectTypeOf<Opened["title"]>().toEqualTypeOf<MaskedText>();
    expectTypeOf<Opened["body"]>().toEqualTypeOf<MaskedText>();
    // A merge's message leaves with the branch that is pushed.
    type Merged = Parameters<typeof GIT.merge>[1];
    expectTypeOf<Merged["message"]>().toEqualTypeOf<MaskedText>();
    // The planted case: a call with unmasked words, or with a program's output, fits neither command.
    expectTypeOf<Omit<Opened, "title"> & { readonly title: string }>().not.toExtend<Opened>();
    expectTypeOf<Omit<Opened, "body"> & { readonly body: string }>().not.toExtend<Opened>();
    expectTypeOf<Omit<Opened, "body"> & { readonly body: RawText }>().not.toExtend<Opened>();
    expectTypeOf<Omit<Merged, "message"> & { readonly message: string }>().not.toExtend<Merged>();
  });
});

describe("PLACE", () => {
  /** A program that leaves a witness when it runs, and prints the path it was given. */
  function plant(folder: string, name: string): string {
    mkdirSync(folder, { recursive: true });
    const path = join(folder, name);
    writeFileSync(path, `#!/bin/sh\n: > '${folder}/ran'\necho "$PATH"\n`, { mode: 0o755 });
    return path;
  }
  const ran = (planted: string): boolean => existsSync(join(planted, "..", "ran"));
  const version = (folder: string): ReturnType<typeof start> => start("git", ["--version"], { folder, deadline: deadlineIn(20_000) });

  interface Case {
    /** Where the program is planted, where the path or the adapter says it is, and where it is started. */
    readonly planted: string;
    readonly named: string;
    readonly folder: string;
  }
  const cases: readonly (readonly [string, () => Case])[] = [
    ["a folder of the project", () => {
      const { clone } = codeHost();
      const planted = plant(join(clone, "node_modules/.bin"), "git");
      return { planted, named: planted, folder: clone };
    }],
    ["a folder of the project, started deep in it", () => {
      const { clone } = codeHost();
      const planted = plant(join(clone, "bin"), "git");
      mkdirSync(join(clone, "a/b"), { recursive: true });
      return { planted, named: planted, folder: join(clone, "a/b") };
    }],
    ["the project, by a link that stands elsewhere", () => {
      const { clone } = codeHost();
      const planted = plant(join(clone, "bin"), "git");
      const named = join(fresh(), "git");
      symlinkSync(planted, named);
      return { planted, named, folder: clone };
    }],
    ["the project, in a repository of its own", () => {
      const { clone } = codeHost();
      git("/", "init", "-q", join(clone, "nested"));
      const planted = plant(join(clone, "nested/bin"), "git");
      return { planted, named: planted, folder: clone };
    }],
    ["another worktree of the project, far from it", () => {
      const { clone } = codeHost();
      const far = join(fresh(), "far");
      git(clone, "worktree", "add", "-q", "--detach", far);
      const planted = plant(join(far, "bin"), "git");
      return { planted, named: planted, folder: clone };
    }],
    ["the project, started in another worktree of it", () => {
      const { clone } = codeHost();
      const far = join(fresh(), "far");
      git(clone, "worktree", "add", "-q", "--detach", far);
      const planted = plant(join(clone, "bin"), "git");
      return { planted, named: planted, folder: far };
    }],
    ["a project with no git folder, started outside it", () => {
      const project = fresh();
      process.env["CLAUDE_PROJECT_DIR"] = project;
      const planted = plant(join(project, "bin"), "git");
      return { planted, named: planted, folder: fresh() };
    }],
    ["another worktree of the project Claude Code names, started outside both", () => {
      const { clone } = codeHost();
      const far = join(fresh(), "far");
      git(clone, "worktree", "add", "-q", "--detach", far);
      process.env["CLAUDE_PROJECT_DIR"] = clone;
      const planted = plant(join(far, "bin"), "git");
      return { planted, named: planted, folder: fresh() };
    }],
  ];
  for (const [where, made] of cases) {
    test(`a git that lies in ${where} is refused by its place and does not run, and neither does a gh`, async () => {
      const { planted, named, folder } = made();
      const refused = failed({ why: "in-the-project" as const, place: planted });
      process.env["PATH"] = `${join(named, "..")}:${PATH}`;
      expect(await version(folder)).toEqual(refused);
      expect(await start({ gh: named, tokens: "environment" }, [], { folder, deadline: deadlineIn(20_000) })).toEqual(refused);
      expect(await start({ gh: "git", tokens: "environment" }, [], { folder, deadline: deadlineIn(20_000) })).toEqual(refused);
      expect(ran(planted)).toBe(false);
      // By its bare name it is the planted one that runs.
      spawnSync("git", ["--version"], { cwd: folder, env: { PATH: process.env["PATH"] } });
      expect(ran(planted)).toBe(true);
    });
  }

  test("where it cannot be told whose a place is, nothing is started, for the project and for the program", async () => {
    const { clone } = codeHost();
    const far = join(fresh(), "far");
    git(clone, "worktree", "add", "-q", "--detach", far);
    const planted = plant(join(far, "bin"), "git");
    process.env["PATH"] = `${join(far, "bin")}:${PATH}`;
    unlinkSync(join(far, ".git"));
    writeFileSync(join(far, ".git"), "gitdir: gone\n");
    const refused = failed({ why: "project-unread" as const, place: join(far, "gone"), code: "not-git" });
    expect(await version(clone)).toEqual(refused);
    expect(ran(planted)).toBe(false);

    process.env["PATH"] = PATH;
    expect(await version(far)).toEqual(refused);
    process.env["CLAUDE_PROJECT_DIR"] = far;
    expect(await version(fresh())).toEqual(refused);
    delete process.env["CLAUDE_PROJECT_DIR"];
    expect((await version(fresh())).ok).toBe(true);
  });

  test("a program outside the project runs, is told the name it was asked for by, and looks for others in no place of the project", async () => {
    const { clone } = codeHost();
    const tools = fresh();
    const [theirs, elsewhere] = [join(clone, "node_modules/.bin"), fresh()];
    mkdirSync(theirs, { recursive: true });
    const linked = join(fresh(), "linked");
    symlinkSync(theirs, linked);
    const gh = plant(tools, "gh");
    process.env["PATH"] = `${theirs}:${linked}:${elsewhere}:/usr/bin:/bin`;
    const said = await start({ gh, tokens: "environment" }, [], { folder: clone, deadline: deadlineIn(20_000) });
    expect(said.ok && said.value.out.raw).toBe(`${elsewhere}:/usr/bin:/bin\n`);
    const found = await version(clone);
    expect(found.ok && found.value.out.raw).toStartWith("git version ");

    const many = join(tools, "many");
    symlinkSync("/bin/sh", many);
    const named = await start({ gh: many, tokens: "environment" }, ["-c", 'echo "$0"'], { folder: clone, deadline: deadlineIn(20_000) });
    expect(named.ok && named.value.out.raw).toBe(`${many}\n`);
  });

  test("what is no program is passed over, and where the path holds none the start says so", async () => {
    const [one, two] = [fresh(), fresh()];
    mkdirSync(join(one, "git"));
    writeFileSync(join(two, "git"), "#!/bin/sh\nexit 0\n", { mode: 0o644 });
    process.env["PATH"] = `${one}:${two}:${PATH}`;
    const found = await version(one);
    expect(found.ok && found.value.out.raw).toStartWith("git version ");
    process.env["PATH"] = `${one}:${two}`;
    expect(await version(one)).toEqual(failed({ why: "no-program" }));
  });
});
