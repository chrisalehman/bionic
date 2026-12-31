// What must hold of the source as text, whatever it does when it runs.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { dirname, join } from "node:path";
import { declare, fieldsOf, type Place, places } from "../tools/ts/declare.ts";
import { MAP, mapText } from "../tools/ts/map.ts";
import { fileAt, filesAt, recordedCommit } from "../tools/ts/recorded.ts";
import { shellAt, tableOf } from "../tools/ts/table.ts";

const ROOT = join(import.meta.dir, "..");
/** A file a section reads must be there: one that is missing ends the test, and never reads as an empty one. */
const textOf = (path: string): string => readFileSync(join(ROOT, path), "utf8");

/** The record of differences: each place the program is meant to differ from the shell, and why. */
const RECORD = "payload/ts/DIFFERENCES.md";
const CHANGED = "Changed lines of a page or a registration";

/** The rows of the table under a heading of the record, without the line of column names and the line of dashes. */
function table(record: string, heading: string): readonly (readonly string[])[] {
  const lines = record.split("\n");
  const from = lines.indexOf(`## ${heading}`);
  if (from < 0) throw new Error(`the record has no part '${heading}'`);
  const rest = lines.slice(from + 1);
  const end = rest.findIndex((line) => line.startsWith("## "));
  return rest.slice(0, end < 0 ? rest.length : end).filter((line) => line.startsWith("|")).slice(2)
    .map((line) => line.slice(1, -1).split(/(?<!\\)\|/).map((cell) => cell.trim().replaceAll("\\|", "|")));
}

const REGISTRATIONS: readonly string[] = ["hooks/hooks.json", "payload/monitors/monitors.json"];
const PAGE_FOLDERS = ["skills", "agents", "payload/commands", "payload/context"];
const isPage = (path: string): boolean => path.endsWith(".md") && PAGE_FOLDERS.some((folder) => path.startsWith(`${folder}/`));

const recordedFiles = (wanted: (path: string) => boolean): ReadonlyMap<string, string> =>
  new Map(filesAt(recordedCommit()).filter(wanted).map((path) => [path, fileAt(recordedCommit(), path)]));

/** A line of a page, as the record writes it: a JSON string, between backticks. */
function written(cell: string): string {
  const line = JSON.parse(cell.replace(/^`|`$/g, "")) as unknown;
  if (typeof line !== "string") throw new Error(`the record writes no line here: ${cell}`);
  return line;
}

/** What is wrong with files that must be the recorded commit's but for the lines the record lists; `-` is a line taken out. */
function changed(recorded: ReadonlyMap<string, string>, now: ReadonlyMap<string, string>, listed: readonly (readonly string[])[]): readonly string[] {
  const faults: string[] = [];
  for (const path of new Set([...recorded.keys(), ...now.keys()])) {
    const [was, is] = [recorded.get(path), now.get(path)];
    if (was === undefined || is === undefined) {
      faults.push(`${path}: ${was === undefined ? "added" : "dropped"}`);
      continue;
    }
    const lines: (string | undefined)[] = was.split("\n");
    for (const [file = "", from = "", to = ""] of listed) {
      if (file !== path) continue;
      const at = lines.indexOf(written(from));
      if (at < 0) faults.push(`${path}: the record lists a line it has not: ${from}`);
      else lines[at] = to === "-" ? undefined : written(to);
    }
    if (lines.filter((line) => line !== undefined).join("\n") !== is) faults.push(`${path}: differs by more than the record lists`);
  }
  return faults;
}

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

// Reading the whole shell takes about fifteen seconds, and several times that on a busy machine, so it is read once.
const WHOLE_SHELL = 240_000;
let read: ReturnType<typeof tableOf> | undefined;
const wholeShell = (): ReturnType<typeof tableOf> => (read ??= tableOf(shellAt(recordedCommit())));

describe("MAP", () => {
  const LONG = WHOLE_SHELL;
  const all = (): readonly Place[] => places(wholeShell());

  /** The functions with no entry at the place that is theirs: an exported function of a module, or the shell file that stays. */
  function without(found: readonly Place[], read: (path: string) => string): readonly string[] {
    const held = new Map<string, ReadonlySet<string>>();
    for (const { module } of found) {
      if (held.has(module)) continue;
      const entry = module.endsWith(".sh") ? /^[ \t]*(\w+)\(\)/gm : /^export (?:async )?function (\w+)/gm;
      held.set(module, new Set([...read(module).matchAll(entry)].map(([, name = ""]) => name)));
    }
    return found.filter(({ module, as }) => !(held.get(module)?.has(as) ?? false)).map(({ file, name, module, as }) => `${file} ${name}: no ${as} in ${module}`);
  }

  test("every function of the shell has an entry, and no two share one but the two forms of time_local", () => {
    const found = all();
    expect(found.length).toBeGreaterThan(3000);
    expect(without(found, textOf)).toEqual([]);
    const taken = new Map<string, string[]>();
    for (const { file, name, module, as } of found) taken.set(`${module} ${as}`, [...(taken.get(`${module} ${as}`) ?? []), `${file} ${name}`]);
    expect([...taken.values()].filter((some) => some.length > 1 && !some.every((one) => one.startsWith("payload/scripts/remove.sh ")))).toEqual([["payload/scripts/lib/time.sh time_local", "payload/scripts/lib/time.sh time_local"]]);
  }, LONG);

  test("it finds a function whose entry is gone, one that is there under another name, and a module that is not there", () => {
    const found = all().filter(({ file }) => file === "payload/scripts/lib/time.sh");
    expect(without(found, textOf)).toEqual([]);
    const planted = (change: (text: string) => string): readonly string[] => without(found, (path) => change(textOf(path)));
    expect(planted((text) => text.replace("export function iso_now(", "function iso_now("))).toEqual(["payload/scripts/lib/time.sh iso_now: no iso_now in payload/ts/scripts/lib/time.ts"]);
    expect(planted((text) => text.replace("export function iso_now(", "export function isoNow("))).toEqual(["payload/scripts/lib/time.sh iso_now: no iso_now in payload/ts/scripts/lib/time.ts"]);
    expect(planted(() => "").length).toBe(found.length);
  }, LONG);

  test("the script that takes bionic away stays shell, and its functions' entries are in it", () => {
    const stays = all().filter(({ module }) => module.endsWith(".sh"));
    expect([...new Set(stays.map(({ module }) => module))]).toEqual(["payload/scripts/remove.sh"]);
    expect(stays.length).toBeGreaterThan(70);
  }, LONG);

  test("the map on file is, byte for byte, the one the tool writes: every function, its place and their number", () => {
    expect(textOf(MAP)).toBe(mapText(all(), recordedCommit()));
  }, LONG);

  test("a map with one name changed is not the one the tool writes", () => {
    const line = "payload/scripts/lib/time.sh\tiso_now\tpayload/ts/scripts/lib/time.ts\tiso_now\n";
    const whole = mapText(all(), recordedCommit());
    expect(whole).toContain(line);
    expect(textOf(MAP).replace(line, line.replace(/iso_now\n$/, "isoNow\n"))).not.toBe(whole);
  }, LONG);
});

describe("REGISTRATIONS", () => {
  const now = (): ReadonlyMap<string, string> => new Map(REGISTRATIONS.map((path) => [path, textOf(path)]));
  const recorded = (): ReadonlyMap<string, string> => recordedFiles((path) => REGISTRATIONS.includes(path));

  test("the registrations of the hooks and the monitor are the recorded commit's, but for lines the record lists", () => {
    expect(changed(recorded(), now(), table(textOf(RECORD), CHANGED))).toEqual([]);
  });

  test("it finds another limit, another matcher and a registration that is gone, and passes a line the record lists", () => {
    const was = recorded();
    const hooks = was.get("hooks/hooks.json") ?? "";
    const limit = /^ *"timeout": \d+.*$/m.exec(hooks)?.[0] ?? "";
    const matcher = /^ *"matcher": "Bash".*$/m.exec(hooks)?.[0] ?? "";
    expect([limit === "", matcher === ""]).toEqual([false, false]);
    const off = "hooks/hooks.json: differs by more than the record lists";
    const edited = (from: string, to: string): ReadonlyMap<string, string> => new Map([...was, ["hooks/hooks.json", hooks.replace(from, to)]]);
    const longer = limit.replace(/\d+/, "999");
    expect(changed(was, edited(limit, longer), [])).toEqual([off]);
    expect(changed(was, edited(matcher, matcher.replace('"Bash"', '"Read"')), [])).toEqual([off]);
    expect(changed(was, new Map([...was].filter(([path]) => path === "hooks/hooks.json")), [])).toEqual(["payload/monitors/monitors.json: dropped"]);
    const listed = (from: string): readonly (readonly string[])[] => table(`## ${CHANGED}\n\n| file | was | is | reason |\n|---|---|---|---|\n| hooks/hooks.json | \`${JSON.stringify(from)}\` | \`${JSON.stringify(longer)}\` | language: planted |\n`, CHANGED);
    expect(changed(was, edited(limit, longer), listed(limit))).toEqual([]);
    expect(changed(was, was, listed("no such line"))).toEqual(['hooks/hooks.json: the record lists a line it has not: `"no such line"`']);
  });
});

describe("PAGES", () => {
  const now = (): ReadonlyMap<string, string> => new Map([...PAGE_FOLDERS].flatMap((folder) =>
    readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" }).map((name) => `${folder}/${name}`).filter(isPage).map((path) => [path, textOf(path)] as const)));
  let kept: ReadonlyMap<string, string> | undefined;
  const recorded = (): ReadonlyMap<string, string> => (kept ??= recordedFiles(isPage));

  test("every skill, role, command and context page is the recorded commit's, but for lines the record lists", () => {
    for (const folder of PAGE_FOLDERS) expect([...recorded().keys()].filter((path) => path.startsWith(`${folder}/`)).length).toBeGreaterThan(3);
    expect(changed(recorded(), now(), table(textOf(RECORD), CHANGED))).toEqual([]);
  });

  test("it finds one word of a page edited, a page added and a page dropped", () => {
    const was = recorded();
    const at = "payload/commands/version.md";
    const page = was.get(at) ?? "";
    expect(page).toMatch(/\bthe\b/);
    expect(changed(was, new Map([...was, [at, page.replace(/\bthe\b/, "a")]]), [])).toEqual([`${at}: differs by more than the record lists`]);
    expect(changed(was, new Map([...was, ["agents/another.md", "a page\n"]]), [])).toEqual(["agents/another.md: added"]);
    expect(changed(was, new Map([...was].filter(([path]) => path !== at)), [])).toEqual([`${at}: dropped`]);
  });
});

describe("DIFFERENCES", () => {
  /** What is wrong with the record, against the map of functions. */
  function recordFaults(record: string, map: string): readonly string[] {
    const found: string[] = [];
    const rows = table(record, "Differences");
    if (!new RegExp(`^Differences: ${rows.length}$`, "m").test(record)) found.push(`it does not state Differences: ${rows.length}`);
    const what = new Map(rows.map(([name = "", text = ""]) => [name, text]));
    if (what.size !== rows.length) found.push("a name stands twice");
    for (const [name = "", text = "", reason = ""] of rows) {
      if (text === "") found.push(`${name}: says not what differs`);
      // One difference has another reason than the language: the refusal that keeps a removal inside its owner.
      if (!(name === "folder-removal" ? /^REQ-20: \S/ : /^language: \S/).test(reason)) found.push(`${name}: its reason cannot be this: ${reason}`);
    }
    for (const needed of ["folder-removal", "judge-clock"]) if (!what.has(needed)) found.push(`${needed}: not listed`);
    if (!(what.get("judge-clock") ?? "").includes("BIONIC_CLOCK_EPOCH")) found.push("judge-clock: does not name the variable");

    // A function that stands in for another is in the map under a name that is not its own.
    const standsIn = map.split("\n").map((line) => line.split("\t")).some(([file = "", name, , as]) => file.endsWith(".sh") && name !== as);
    if (what.has("stand-ins") !== standsIn) found.push(standsIn ? "stand-ins: not listed, and the map has a function under another name" : "stand-ins: listed, and the map has no function under another name");

    for (const [file = "", , , reason = ""] of table(record, CHANGED)) {
      if (!isPage(file) && !REGISTRATIONS.includes(file)) found.push(`${file}: is no page and no registration`);
      if (!/^language: \S/.test(reason)) found.push(`${file}: a changed line has no reason of the language`);
    }
    return found;
  }

  test("the record states its count, gives each difference a reason it may have, and names the stand-ins the map holds", () => {
    expect(textOf("payload/ts/kit/clock.ts")).toContain("BIONIC_CLOCK_EPOCH");
    expect(recordFaults(textOf(RECORD), textOf(MAP))).toEqual([]);
  });

  test("it finds a difference that the record does not list, a reason it may not have, and stand-ins that the map does not bear out", () => {
    const [record, map] = [textOf(RECORD), textOf(MAP)];
    const rows = table(record, "Differences").length;
    const planted = (from: string | RegExp, to: string): readonly string[] => recordFaults(record.replace(from, to), map);
    const unlisted = /\n\| stand-ins \|[^\n]*/;
    /** The map with every function under its own name. */
    const own = map.replace(/^([^\t\n]*\t([^\t\n]*)\t[^\t\n]*\t).*$/gm, "$1$2");
    expect(planted(unlisted, "")).toEqual([`it does not state Differences: ${rows - 1}`, "stand-ins: not listed, and the map has a function under another name"]);
    expect(recordFaults(record, own)).toEqual(["stand-ins: listed, and the map has no function under another name"]);
    expect(recordFaults(record.replace(unlisted, ""), own)).toEqual([`it does not state Differences: ${rows - 1}`]);
    expect(planted(/\n\| folder-removal \|[^\n]*/, "")).toEqual([`it does not state Differences: ${rows - 1}`, "folder-removal: not listed"]);
    expect(planted(/(\| folder-removal \|.*\| )REQ-20: /, "$1language: ")[0]).toStartWith("folder-removal: its reason cannot be this: language: ");
    expect(planted(/(\| judge-clock \|.*\| )language: /, "$1REQ-20: ")[0]).toStartWith("judge-clock: its reason cannot be this: REQ-20: ");
    expect(planted("BIONIC_CLOCK_EPOCH", "a variable")).toEqual(["judge-clock: does not name the variable"]);
    expect(planted(`## ${CHANGED}\n`, `## ${CHANGED}\n\n| file | was | is | reason |\n|---|---|---|---|\n| agents/critic.md | \`"a"\` | \`"b"\` | it reads better |\n`)).toEqual(["agents/critic.md: a changed line has no reason of the language"]);
  });

  test("a source or a part of the record that is not there fails the section, and is not read as empty", () => {
    expect(() => textOf("payload/ts/kit/another-clock.ts")).toThrow("ENOENT");
    expect(() => table(textOf(RECORD).replace(`## ${CHANGED}`, "## Another part"), CHANGED)).toThrow(`the record has no part '${CHANGED}'`);
  });
});

/** What git answers of this repository, or nothing where it refuses the question. */
function git(cwd: string, ...args: readonly string[]): string | undefined {
  const ran = spawnSync("git", args, { cwd, encoding: "utf8" });
  return ran.status === 0 ? ran.stdout.trim() : undefined;
}
/** The main checkout, whose untracked project folder every work tree shares. */
const mainCheckout = (): string => dirname(git(ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir") ?? "");

describe("TRIAL", () => {
  const REPORT = ".bionic/docs/record/wave-01-typescript-port/research-record-trial.md";
  function trialFaults(report: string | undefined): readonly string[] {
    if (report === undefined) return ["the report is not on file"];
    const commit = /^Commit `([0-9a-f]{40})`/m.exec(report)?.[1];
    if (commit === undefined) return ["the report names no commit"];
    return git(ROOT, "cat-file", "-t", commit) === "commit" ? [] : [`${commit} is no commit of this repository`];
  }

  test("the report of the trial of recording and replay is on file and names the commit it ran on", () => {
    const at = join(mainCheckout(), REPORT);
    // This file may be absent, and that is what the section is for: its absence is a fault of its own, never an empty report.
    expect(trialFaults(existsSync(at) ? readFileSync(at, "utf8") : undefined)).toEqual([]);
  });

  test("it finds a report that is missing, one that names no commit and one that names none the repository holds", () => {
    expect(trialFaults(`# Trial\n\nCommit \`${recordedCommit()}\`, in a clone.\n`)).toEqual([]);
    expect(trialFaults(undefined)).toEqual(["the report is not on file"]);
    expect(trialFaults("# Trial\n\nRun on the newest commit.\n")).toEqual(["the report names no commit"]);
    expect(trialFaults(`Commit \`${"0".repeat(40)}\`\n`)).toEqual([`${"0".repeat(40)} is no commit of this repository`]);
  });
});

describe("PRIVATE", () => {
  // The scan reads every tracked file, and builds a repository of its own to prove that it can find each entry.
  const LONG = 240_000;

  /** The list of what may stand in no file, by the path the project's release check is given. It is kept outside every checkout. */
  function privateList(): string {
    const config = readFileSync(join(mainCheckout(), ".bionic/config.yaml"), "utf8");
    return /^release-check: bash tests\/lib\/release-check\.sh (\S+)$/m.exec(config)?.[1] ?? "";
  }
  /** The release check's own search for private names, over what the clone holds at its head and over no history. */
  const scan = (clone: string): ReturnType<typeof spawnSync> =>
    spawnSync("bash", ["tests/lib/name-scan.sh", privateList()], { cwd: clone, encoding: "utf8", env: { ...process.env, BIONIC_CHECK_BASE: git(clone, "rev-parse", "HEAD") } });

  test("no tracked file holds a path of this machine or a line the private list keeps out, and a planted one is found", () => {
    const clone = join(mkdtempSync(join(tmpdir(), "private-")), "clone");
    expect(git(ROOT, "clone", "-q", "--shared", "--no-checkout", ROOT, clone)).toBe("");
    expect(git(clone, "checkout", "-q", git(ROOT, "rev-parse", "HEAD") ?? "")).toBe("");
    const clean = scan(clone);
    expect(String(clean.stdout)).toMatch(/^entries=[1-9]\d* hits=0 /m);
    expect(clean.status).toBe(0);

    writeFileSync(join(clone, "planted.ts"), `// kept in ${userInfo().homedir}/notes\n`);
    expect(git(clone, "add", "planted.ts")).toBe("");
    expect(git(clone, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", "commit", "-q", "--no-verify", "-m", "planted")).toBe("");
    const found = scan(clone);
    expect(String(found.stdout)).toMatch(/^HIT entry=\d+ at blob [0-9a-f]{12} line 1$/m);
    expect(found.status).toBe(1);
  }, LONG);
});

describe("DECLARE", () => {
  const LIB = "payload/scripts/lib/small.sh";
  const HOOK = "hooks/small.sh";
  const [LIB_TS, HOOK_TS] = ["payload/ts/scripts/lib/small.ts", "payload/ts/hooks/small.ts"];
  const MAIN = "// The entry.\n// The modules of the doors and the parts.\n// What follows is written by hand.\nrun();\n";
  const SMALL = `said() { printf '%s\\n' "$1"; }
sm_mark() {  # <name> [<the value>] -> name: value
  said "$1: \${2:-none}"
}
sm_has() { grep -q "$2" "$1"; }
sm_set() { local v="$1"; SM_ROW="$v"; SM_LIST=(a b); }
sm_last() { [ $# -gt 1 ] || return 2; tail -n "$2" "$1"; }
sm_count() { grep -c .; }
sm_stop() { said "$1"; exit 3; }
sm_try() { [ -n "$1" ] || sm_stop "nothing"; said "$1"; }
sm_over() { ( said() { printf 'over %s\\n' "$1"; }; sm_mark a b ); }
SM_ROW=""
`;
  const SCRIPT = `#!/bin/bash
. "$BIONIC_LIB/small.sh"
sm_mark a; sm_mark a b
sm_has f x && sm_set "$1" && echo "$SM_ROW" "\${SM_LIST[0]}"
x="$(sm_last a)" || exit 1
printf 'a\\n' | sm_count
sm_try "$x"; sm_over
SM_ROW=mine
SM_WAY=quick sm_way
`;
  const shell = (lib = SMALL, hook = SCRIPT): ReadonlyMap<string, string> => new Map([[LIB, `${lib}sm_way() { echo "$SM_WAY"; }\n`], [HOOK, hook]]);
  const made = (texts: ReadonlyMap<string, string>, there: Readonly<Record<string, string>> = {}): ReturnType<typeof declare> => declare(texts, "", (path) => ({ "payload/ts/main.ts": MAIN, ...there })[path]);
  const heads = (text = ""): readonly string[] => text.split("\n").filter((line) => line.startsWith("export "));

  test("each function is declared as the shell uses it: its shape, its arguments, what it is fed, who may write", () => {
    const { files, differs } = made(shell());
    expect(differs).toEqual([]);
    expect(heads(files.get(LIB_TS))).toEqual([
      "export function said(st: State, arg1: string): Prints {",
      'export function sm_mark(st: State, name: string, value = ""): Prints {',
      "export function sm_has(st: State, arg1: string, arg2: string): StatusOnly<number> {",
      'export function sm_set(st: State, v: string): Sets<"SM_LIST" | "SM_ROW"> {',
      "export function sm_last(st: State, arg1: string, arg2?: string): PrintsStatus<number> {",
      "export function sm_count(st: State, input: string): Prints {",
      "export function sm_stop(st: State & Voice, arg1: string): Ends {",
      "export function sm_try(st: State & Voice, arg1: string): Acts {",
      "export function sm_over(st: State): Prints {",
      "export function sm_over__said(st: State, arg1: string): Prints {",
      "export function sm_way(st: State, given: { readonly SM_WAY?: string } = {}): Prints {",
      "export function load(st: State): Acts {",
    ]);
    expect(heads(files.get(HOOK_TS))).toEqual(["export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {"]);
  });

  test("the state has each shared variable once, under its owner, and the functions that others stand in for; the entry has the doors", () => {
    const { files } = made(shell());
    const state = files.get("payload/ts/state.ts") ?? "";
    expect(state).toContain(`  // ${LIB}\n  SM_LIST: readonly string[]; SM_ROW: string;\n`);
    expect(state).toContain('    SM_LIST: [], SM_ROW: env["SM_ROW"] ?? "",\n');
    expect(state).toContain("  said: typeof said;\n");
    expect(state).not.toContain("SM_WAY");
    expect(state).toContain(`  ["${LIB}", load_lib_small],\n`);
    // What a file defines as it loads: not what a function makes as it runs, nor what a subshell alone has.
    const made_later = made(shell(`${SMALL}  sm_in() { sm_inner() { :; }; }\nx="$( sm_gone() { :; }; sm_gone )"\nif [ -n "$x" ]; then sm_two() { :; }; else sm_two() { echo; }; fi\n`, `${SCRIPT}hook_own() { :; }\nhook_own\n`)).files.get("payload/ts/state.ts") ?? "";
    expect(made_later).toContain(`new Map([\n  ["${HOOK}", new Set([\n    "hook_own",\n  ])],\n  ["${LIB}", new Set([\n    "said", "sm_mark", "sm_has", "sm_set", "sm_last", "sm_count", "sm_stop", "sm_try", "sm_over", "sm_in", "sm_two", "sm_way",\n  ])],\n]);\n`);
    const main = files.get("payload/ts/main.ts") ?? "";
    expect(main).toContain(`  ["${HOOK}", door_hooks_small],\n`);
    expect(main.startsWith("// The entry.\n") && main.endsWith("\n// What follows is written by hand.\nrun();\n")).toBe(true);
  });

  /** The variables the state holds, as its type declares them. */
  const fieldsIn = (state = ""): readonly string[] => [...(/^export interface State extends Shell \{\n([^}]*)^\}/m.exec(state)?.[1] ?? "").matchAll(/(?<=^  |; )\w+: (?:readonly string\[\]|string|number(?: \| "")?);/gm)].map(([one]) => one).sort();
  const kept = (lib: string, hook = ""): readonly string[] => fieldsIn(made(new Map([[LIB, `${lib}\n`], [HOOK, `. "$BIONIC_LIB/small.sh"\n${hook}\n`]])).files.get("payload/ts/state.ts"));

  test("the state holds every variable that outlives a call of the recorded shell, one that a single function names among them", () => {
    const held = fieldsIn(textOf("payload/ts/state.ts"));
    expect(held).toContain("_LC_ASKED: string;");
    expect(held).toEqual(fieldsOf(wholeShell()).map(({ name, type }) => `${name}: ${type};`).sort());
  }, WHOLE_SHELL);

  test("it refuses a variable that has the name of what the state holds for itself or of its voice", () => {
    for (const name of ["out", "err", "loaded", "env"]) expect(() => kept(`k() { ${name}="$${name}$1"; }\nk a`)).toThrow(`${name} is the state's own, so it can hold no variable of that name: say by hand how these give it back:\n${LIB} k`);
    expect(() => kept(`k() { echo "$out"; }\ng() { local out=1; k; }\ng`)).toThrow("out is the state's own");
    expect(kept(`k() { outs="$outs$1"; }\nk a`)).toEqual(["outs: string;"]);
  });

  test("a name one function alone assigns is a field where some way reads it before that call has assigned it", () => {
    expect(kept(`k() { [ "$A" != "$1" ] || return 0; A="$1"; }\nk a`)).toEqual(["A: string;"]);
    expect(kept(`k() { N=$((N + 1)); echo "$1"; }\nk a`)).toEqual(["N: string;"]);
    expect(kept(`k() { [ -z "$1" ] || A=1; echo "$A"; }\nk a`)).toEqual(['A: number | "";']);
    // An empty list assigns nothing, and an element leaves the others as they were.
    expect(kept(`k() { for V in $1; do :; done; echo "$V"; }\nk a`)).toEqual(["V: string;"]);
    expect(kept(`k() { L[1]="$1"; echo "\${L[0]}"; }\nk a`)).toEqual(["L: readonly string[];"]);
    // A library's own lines run again each time it is loaded.
    expect(kept(`[ -z "$DONE" ] || return 0\nDONE=1`)).toEqual(["DONE: number;"]);
  });

  test("a name every way assigns before it reads, or that is assigned in a subshell alone, is no field", () => {
    expect(kept(`k() { A="$1"; echo "$A"; }\nk a`)).toEqual([]);
    expect(kept(`k() { if [ -n "$1" ]; then A=1; else A=2; fi; echo "$A"; }\nk a`)).toEqual([]);
    expect(kept(`k() { for V in a $1; do :; done; echo "$V"; }\nk a`)).toEqual([]);
    expect(kept(`k() { L=(); L[1]="$1"; echo "\${L[0]}"; }\nk a`)).toEqual([]);
    const adds = `A="$A$1"; echo "$A"`;
    expect([kept(`k() { ${adds}; }\nk a`), kept(`k() { ( ${adds} ); }\nk a`), kept(`k() { echo "$(${adds})"; }\nk a`)]).toEqual([["A: string;"], [], []]);
    // A script's own lines run once, so nothing of theirs is there for a second time.
    expect(kept("", `[ -z "$DONE" ] || exit 0; DONE=1`)).toEqual([]);
  });

  test("a name one function assigns for a caller that holds it as its own is a field where the caller reads it afterwards", () => {
    const k = `k() { A="$1"; }`;
    expect(kept(`${k}\ng() { local A; k a; echo "$A"; }\ng`)).toEqual(["A: string;"]);
    expect(kept(`${k}\ng() { local A; k a; }\ng`)).toEqual([]);
  });

  test("what waits is a promise, and so is all that calls it; what it starts beside itself makes nobody wait", () => {
    const at = "payload/scripts/lib/opinion.sh";
    const { files } = made(new Map([[at, `opinion_ask() { sleep 1; echo "$1"; }
op_on() { opinion_ask a; }
op_in() { local t; t="$(opinion_ask a)"; echo "$t"; }
op_beside() { opinion_ask a & }
op_none() { echo a; }
op_on; op_in; op_beside; op_none
`]]));
    expect(heads(files.get("payload/ts/scripts/lib/opinion.ts"))).toEqual([
      "export async function opinion_ask(st: State & Voice, arg1: string): Later<Acts> {",
      "export async function op_on(st: State & Voice): Later<Acts> {",
      "export async function op_in(st: State): Later<Prints> {",
      "export function op_beside(st: State & Voice): Acts {",
      "export function op_none(st: State): Prints {",
      "export function load(st: State): Acts {",
    ]);
    expect(files.get("payload/ts/main.ts")).toContain('  ["opinion_ask", (st, _, [arg1 = ""]) => opinion_ask(st, arg1)],\n');
  });

  test("run again, it adds what the shell gained, keeps every body, and names a declaration that is another now", () => {
    const first = made(shell()).files;
    const lib = (first.get(LIB_TS) ?? "").replace('  return unwritten("sm_has");', "  // Written by a person.\n  return 1;");
    const again = made(shell(), { ...Object.fromEntries(first), [LIB_TS]: lib });
    expect([again.files.get(LIB_TS), again.differs, again.files.get("payload/ts/main.ts")]).toEqual([lib, [], first.get("payload/ts/main.ts")]);
    const more = made(shell(SMALL.replace("sm_set() {", "sm_new() { printf 'a' >&2; exit 4; }\nsm_set() {").replace('sm_has() { grep -q "$2" "$1"; }', "sm_has() { grep -c a f; }"), SCRIPT), { ...Object.fromEntries(first), [LIB_TS]: lib });
    const text = more.files.get(LIB_TS) ?? "";
    expect(text).toContain("  // Written by a person.\n  return 1;\n}\n\n/** Can end the program with 4. */\nexport function sm_new(st: State): Ends {\n");
    expect(text.replace(/\/\*\* Can end the program with 4\. \*\/\nexport function sm_new[^}]*\}\n\n/, "")).toBe(lib);
    expect(more.differs.length).toBe(1);
    expect(more.differs[0]).toStartWith(`${LIB_TS} sm_has: is\n`);
  });

  test("it refuses a function that waits, or runs what it is handed, until a person has said how", () => {
    expect(() => made(shell(`${SMALL}sm_wait() { sleep 1; }\n`))).toThrow(`${LIB} sm_wait: waits, and nothing here says how`);
    expect(() => made(shell(`${SMALL}sm_run() { "$1" < /dev/null > /dev/null; }\n`))).toThrow(`${LIB} sm_run: runs or sets what it is handed by name`);
    expect(() => made(new Map([["payload/scripts/lib/slots.sh", "a() { :; }\n"]]))).toThrow("payload/scripts/lib/slots.sh _slots_lock: settled here, and the shell has no such function");
  });
});
