// The store on the disk: where its places lie, and its two ways of being changed, by many real processes at once and with some of them
// killed in the middle. Each process is support/store-process.ts. They are ended by what they said and never by a time, so a busy
// machine makes these cases slower and no different, and their limit is far from what they need.
import "./preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { type ChildProcess, spawn, spawnSync } from "node:child_process";
import { appendFileSync, chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, statSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join } from "node:path";
import { createInterface } from "node:readline";
import { readJson } from "../payload/ts/claude-code/protocol.ts";
import { fixedName, type OwnedPath, type OwningFolder } from "../payload/ts/core/ids.ts";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { keepCopy } from "../payload/ts/formats/change.ts";
import { closeOutCall } from "../payload/ts/formats/claims/close-out-call.ts";
import { documentCopy } from "../payload/ts/formats/claims/document-copy.ts";
import { read, type RecordRead, write } from "../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { apply } from "../payload/ts/operations/apply.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { protectedStoreInHome } from "../payload/ts/system/owned.ts";
import { makeStore, namesKept, passOverWorktrees, type Project, projectKey, protectedStoreOf, putClaim, putEntry, putWhole, readKept } from "../payload/ts/system/store.ts";
import { code, fileCalls, sources, UNREAD } from "./shape/sources.ts";
import { git } from "./support/host.ts";
import { modeOf } from "./support/mode-of.ts";
import { claimAt, claimText, entryOf, type Order, recordAt, type Work } from "./support/store-process.ts";
import { valueOf } from "./support/value-of.ts";

const LONG = 180_000;
const TMP = realpathSync(mkdtempSync(join(tmpdir(), "store-")));
const pathOf = (at: OwnedPath): string => join(at.owner.path, ...at.names);

/** A project and Claude Code's folder beside it, in a folder of their own. */
function world(git: "git" | "no git" = "git"): Project {
  const top = mkdtempSync(join(TMP, "w-"));
  const [folder, claudeHome] = [join(top, "project"), join(top, "claude")];
  for (const one of [folder, claudeHome]) mkdirSync(one);
  writeFileSync(join(claudeHome, ".claude.json"), "{}");
  return { folder, claudeHome, gitFolder: succeeded(git === "git" ? gitIn(folder) : null) };
}
function gitIn(folder: string): string {
  const git = join(folder, ".git");
  for (const one of ["objects", "refs"]) mkdirSync(join(git, one), { recursive: true });
  writeFileSync(join(git, "HEAD"), "ref: refs/heads/main\n");
  return git;
}
const storeOf = (project: Project): OwningFolder => valueOf(protectedStoreOf(project));

// ---- the processes

const running = new Set<ChildProcess>();
afterEach(() => {
  for (const child of running) child.kill("SIGKILL");
  running.clear();
});

interface Process {
  /** What it has said, without the word that it is ready. */
  readonly said: readonly string[];
  /** Waits until it has said so many lines. */
  readonly says: (lines: number) => Promise<void>;
  readonly tell: (line: string) => void;
  readonly kill: () => void;
  /** What ended it: a code or a signal. */
  readonly ended: Promise<number | string | null>;
}
/** Starts them all and lets none begin before every one of them is ready. */
async function together(project: Project, works: readonly Work[]): Promise<readonly Process[]> {
  const all = works.map((work) => begin({ project: { ...project, gitFolder: valueOf(project.gitFolder) }, work }));
  await Promise.all(all.map(({ ready }) => ready));
  for (const one of all) one.tell("begin");
  return all;
}
function begin(order: Order): Process & { readonly ready: Promise<void> } {
  const child = spawn(process.execPath, ["--no-env-file", "--config=/dev/null", join(import.meta.dir, "support/store-process.ts"), JSON.stringify(order)], { stdio: ["pipe", "pipe", "pipe"] });
  running.add(child);
  const lines: string[] = [];
  let err = "";
  let over = false;
  const waits = new Set<() => void>();
  const wake = (): void => { for (const one of waits) one(); };
  child.stderr.on("data", (bytes: Buffer) => { err += bytes.toString(); });
  // One that was killed takes no more lines.
  child.stdin.on("error", () => {});
  createInterface({ input: child.stdout }).on("line", (line) => { lines.push(line); wake(); });
  const ended = new Promise<number | string | null>((resolve) => child.on("close", (code, signal) => { over = true; running.delete(child); wake(); resolve(code ?? signal); }));
  const reach = (count: number): Promise<void> => new Promise((resolve, reject) => {
    const look = (): void => {
      if (lines.length < count && !over) return;
      waits.delete(look);
      if (lines.length >= count) resolve();
      else reject(new Error(`the process ended before it said ${count} lines: ${err}`));
    };
    waits.add(look);
    look();
  });
  return {
    get said() { return lines.slice(1); },
    says: (count) => reach(count + 1),
    ready: reach(1),
    tell: (line) => { child.stdin.write(`${line}\n`); },
    kill: () => { child.kill("SIGKILL"); },
    ended,
  };
}

/**
 * What a change gives in a process that may make no file longer than 2048 bytes, which is how the system ends a write on a full disk:
 * with a part of it done. The places are made where no file may hold a byte.
 */
function onAFullDisk(...[change, ...given]: readonly ["putEntry" | "putClaim", OwnedPath, string] | readonly ["makeStore", Project]): unknown {
  const script = `process.on("SIGXFSZ", () => {}); const store = await import(${JSON.stringify(join(import.meta.dir, "../payload/ts/system/store.ts"))}); console.log(JSON.stringify(await store.${change}(...${JSON.stringify(given)})));`;
  const ran = spawnSync("/bin/sh", ["-c", `ulimit -f ${change === "makeStore" ? 0 : 4}; exec "$0" --no-env-file --config=/dev/null -e "$1"`, process.execPath, script], { encoding: "utf8" });
  if (ran.stderr !== "") throw new Error(ran.stderr);
  return valueOf(readJson(ran.stdout));
}

// ---- what a record holds

const recordOf = async (store: OwningFolder): Promise<RecordRead<SessionEntry>> => valueOf(read(sessionRecord, await readKept(recordAt(store))));

/** The numbers of each writer's entries in the order they stand in, where each entry is whole to the letter. */
function numbersByWriter(entries: readonly SessionEntry[], fillings: readonly number[]): ReadonlyMap<number, readonly number[]> {
  const found = new Map<number, number[]>();
  for (const entry of entries) {
    const [writer = -1, number = -1] = (entry.entry.kind === "told" ? entry.entry.what : "").split(":").map(Number);
    if (!Bun.deepEquals(entry, entryOf(writer, number, fillings))) throw new Error(`an entry of writer ${writer} is not as it was written: ${JSON.stringify(entry).slice(0, 200)}`);
    found.set(writer, [...(found.get(writer) ?? []), number]);
  }
  return found;
}
const upTo = (count: number): readonly number[] => Array.from({ length: count }, (_, number) => number);

describe("TOGETHER", () => {
  /** Short, as most entries are; a page of a file and more; and longer than what was measured before. */
  const FILLINGS = [100, 5000, 70_000];

  test("twenty processes add to one record and five of them are killed: every entry is there once and whole, and every reader counts the same", async () => {
    const project = world();
    const store = storeOf(project);
    const ENTRIES = 60;
    const writers = upTo(20);
    const isKilled = (writer: number): boolean => writer % 4 === 0;
    const processes = await together(project, [
      ...writers.map((writer): Work => ({ does: "add", writer, entries: isKilled(writer) ? 300 : ENTRIES, fillings: FILLINGS, waits: isKilled(writer) })),
      { does: "watch" }, { does: "watch" },
    ]);
    const [adding, watching] = [processes.slice(0, 20), processes.slice(20)];
    const ends = await Promise.all(adding.map(async (one, writer) => {
      // Each at another point of its work, and long before its end.
      if (isKilled(writer)) await one.says(2 + writer * 2).then(one.kill);
      return one.ended;
    }));
    expect(ends).toEqual(writers.map((writer) => (isKilled(writer) ? "SIGKILL" : 0)));
    for (const one of watching) one.tell("the writers are gone");
    expect(await Promise.all(watching.map((one) => one.ended))).toEqual([0, 0]);

    const record = await recordOf(store);
    expect(record.damaged).toEqual([]);
    const found = numbersByWriter(record.entries, FILLINGS);
    expect([...found.keys()].sort((a, b) => a - b)).toEqual([...writers]);
    for (const writer of writers) {
      const numbers = found.get(writer) ?? [];
      expect({ writer, numbers }).toEqual({ writer, numbers: upTo(numbers.length) });
      // One that was killed had added what it said, and one more where it was killed before it said so.
      const said = adding[writer]?.said.length ?? 0;
      if (isKilled(writer)) expect([said, said + 1]).toContain(numbers.length);
      else expect([said, numbers.length]).toEqual([ENTRIES, ENTRIES]);
    }
    const path = pathOf(recordAt(store));
    expect(statSync(path).size).toBe(record.entries.reduce((sum, entry) => sum + 1 + Buffer.byteLength(write(sessionRecord, entry)), 0));
    expect([modeOf(path), modeOf(dirname(path)), readdirSync(dirname(path))]).toEqual(["600", "700", [basename(path)]]);

    // Who read while it grew saw it grow, and never met a part of an entry.
    for (const one of watching) {
      expect(one.said.filter((line) => !/^[0-9]+ \[\]$/.test(line))).toEqual([]);
      const counts = one.said.map((line) => Number(line.split(" ")[0]));
      expect(counts).toEqual(counts.toSorted((a, b) => a - b));
      expect(counts.at(-1)).toBe(record.entries.length);
      expect(new Set(counts).size).toBeGreaterThan(2);
    }
  }, LONG);

  test("entries as long as one may be do not mix either", async () => {
    const project = world();
    const FILLING = [1024 * 1024 - 1000];
    const processes = await together(project, upTo(8).map((writer): Work => ({ does: "add", writer, entries: 4, fillings: FILLING, waits: false })));
    expect(await Promise.all(processes.map((one) => one.ended))).toEqual(processes.map(() => 0));
    const record = await recordOf(storeOf(project));
    expect(record.damaged).toEqual([]);
    expect([...numbersByWriter(record.entries, FILLING).values()]).toEqual(upTo(8).map(() => upTo(4)));
  }, LONG);

  test("what a stopped writer left stands alone on its line, which is named by its number, and takes no other entry with it", async () => {
    const project = world();
    const store = storeOf(project);
    const line = (number: number): string => write(sessionRecord, entryOf(20, number, FILLINGS));
    for (const number of upTo(3)) valueOf(await putEntry(recordAt(store), line(number)));
    // Each entry has an empty line before it, so this one is cut on line 8.
    appendFileSync(pathOf(recordAt(store)), `\n${line(3).slice(0, 60)}`);
    const processes = await together(project, upTo(8).map((writer): Work => ({ does: "add", writer, entries: 5, fillings: FILLINGS, waits: false })));
    expect(await Promise.all(processes.map((one) => one.ended))).toEqual(processes.map(() => 0));

    const record = await recordOf(store);
    expect(record.damaged).toEqual([{ line: 8, how: "not-json" }]);
    const found = numbersByWriter(record.entries, FILLINGS);
    expect(found.get(20)).toEqual(upTo(3));
    for (const writer of upTo(8)) expect(found.get(writer)).toEqual(upTo(5));

    // And each of several is named, the last one too, which nobody has written behind.
    valueOf(await putEntry(recordAt(store), line(4)));
    appendFileSync(pathOf(recordAt(store)), "\nno entry\n{\"format\":\"another\",\"version\":1}\n\n{\"for");
    const last = 2 * (3 + 40 + 1) + 1;
    const more = await recordOf(store);
    expect(more.damaged).toEqual([{ line: 8, how: "not-json" }, { line: last + 2, how: "not-json" }, { line: last + 3, how: "not-this-format" }, { line: last + 5, how: "no-line-end" }]);
    expect(more.entries.length).toBe(3 + 40 + 1);
  }, LONG);

  test("an entry that is too long is refused and the record stands as it stood, and what is no one line is a fault of the program", async () => {
    const at = recordAt(storeOf(world()));
    const LONGEST = 1024 * 1024;
    expect(await putEntry(at, `${"é".repeat(LONGEST / 2)}\n`)).toEqual({ ok: true, value: "added" });
    for (const longer of [`${"a".repeat(LONGEST + 1)}\n`, `${"é".repeat(LONGEST / 2)}a\n`]) expect(await putEntry(at, longer)).toEqual({ ok: false, error: { path: pathOf(at), code: "too-long" } });
    expect(statSync(pathOf(at)).size).toBe(LONGEST + 2);
    for (const wrong of ["", "\n", "no end", "two\nlines\n", "one\n\n"]) await expect(putEntry(at, wrong)).rejects.toThrow("an entry is one whole line");
    expect(statSync(pathOf(at)).size).toBe(LONGEST + 2);
  });

  test("where the system writes only a part of an entry, it is said, and the next entry is whole", async () => {
    const project = world();
    const at = recordAt(storeOf(project));
    valueOf(await putEntry(at, write(sessionRecord, entryOf(1, 0, [100]))));
    expect(onAFullDisk("putEntry", at, write(sessionRecord, entryOf(1, 1, [5000])))).toEqual({ ok: false, error: { path: pathOf(at), code: "cut-short" } });
    valueOf(await putEntry(at, write(sessionRecord, entryOf(1, 2, [100]))));
    const record = await recordOf(storeOf(project));
    expect([record.damaged, record.entries]).toEqual([[{ line: 4, how: "not-json" }], [entryOf(1, 0, [100]), entryOf(1, 2, [100])]]);
  }, LONG);
});

describe("ONE-ONLY", () => {
  test("of twenty processes one wins each name, the file says which, and the name of a winner that was killed stays", async () => {
    const project = world();
    const store = storeOf(project);
    const ROUNDS = 60;
    let trying = (await together(project, upTo(20).map((writer): Work => ({ does: "claim", writer })))).map((one, writer) => ({ ...one, writer, said: () => one.said }));
    const textAt = (count: number): string => readFileSync(pathOf(claimAt(store, count)), "utf8");
    const winners: number[] = [];
    for (let count = 1; count <= ROUNDS; count += 1) {
      const before = trying.map(({ said }) => said().length);
      for (const one of trying) one.tell(String(count));
      await Promise.all(trying.map((one, place) => one.says((before[place] ?? 0) + 1)));
      const won = trying.filter((one) => one.said().at(-1)?.startsWith(`${count} claimed `));
      const [winner] = won;
      if (winner === undefined || won.length > 1) throw new Error(`${won.length} won the name ${count}`);
      // Each of the others read whose it is at once.
      expect(trying.map((one) => one.said().at(-1))).toEqual(trying.map((one) => `${count} ${one === winner ? "claimed" : "taken"} ${winner.writer}`));
      winners.push(winner.writer);
      expect(textAt(count)).toBe(claimText(winner.writer, count));
      if (count % 10 !== 0) continue;
      winner.kill();
      expect(await winner.ended).toBe("SIGKILL");
      trying = trying.filter((one) => one !== winner);
      expect(await putClaim(claimAt(store, count), claimText(20, count))).toEqual({ ok: true, value: "taken" });
      expect(textAt(count)).toBe(claimText(winner.writer, count));
    }
    for (const [place, winner] of winners.entries()) {
      const at = claimAt(store, place + 1);
      expect(textAt(place + 1)).toBe(claimText(winner, place + 1));
      // Nobody left the file it came with.
      expect([readdirSync(dirname(pathOf(at))), modeOf(pathOf(at))]).toEqual([["call.json"], "600"]);
    }
    expect(new Set(winners).size).toBeGreaterThan(1);
  }, LONG);

  test("a process that is killed while it claims leaves a name that is not there or one that is whole, and the next one claims on", async () => {
    const project = world();
    const store = storeOf(project);
    const claiming = await together(project, upTo(6).map((writer): Work => ({ does: "claim-on", writer, names: 2000 })));
    await Promise.all(claiming.map(async (one, writer) => {
      await one.says(20 + writer * 10);
      one.kill();
      expect(await one.ended).toBe("SIGKILL");
    }));
    const folder = dirname(dirname(pathOf(claimAt(store, 1))));
    const counts = readdirSync(folder).map(Number).filter((count) => existsSync(pathOf(claimAt(store, count)))).sort((a, b) => a - b);
    expect(counts.length).toBeGreaterThanOrEqual(70);
    expect(counts).toEqual(counts.map((_, place) => place + 1));
    const claimed = claiming.map((one) => new Set(one.said.filter((line) => line.endsWith(" claimed")).map((line) => Number(line.split(" ")[0]))));
    for (const count of counts) {
      const value = valueOf(read(closeOutCall, await readKept(claimAt(store, count))));
      const writer = value.found ? value.value.core.pid : -1;
      // Where nobody said that it had won the name, the winner was killed before it could.
      const winners = upTo(6).filter((one) => claimed[one]?.has(count));
      expect({ count, winners: winners.length === 0 ? [writer] : winners }).toEqual({ count, winners: [writer] });
    }
    const next = claimAt(store, counts.length + 1);
    expect(await putClaim(next, claimText(7, counts.length + 1))).toEqual({ ok: true, value: "claimed" });
    expect(await putClaim(next, claimText(8, counts.length + 1))).toEqual({ ok: true, value: "taken" });
    expect(readFileSync(pathOf(next), "utf8")).toBe(claimText(7, counts.length + 1));
  }, LONG);

  test("a claim whose file cannot be written whole leaves the name free", async () => {
    const at = claimAt(storeOf(world()), 1);
    expect(onAFullDisk("putClaim", at, "x".repeat(5000))).toEqual({ ok: false, error: { path: pathOf(at), code: "EFBIG" } });
    expect(readdirSync(dirname(pathOf(at)))).toEqual([]);
    expect(onAFullDisk("putClaim", at, "x".repeat(500))).toEqual({ ok: true, value: "claimed" });
  }, LONG);

  test("bytes are kept under a name as they are, and a name that anything stands at is taken", async () => {
    const store = storeOf(world());
    const at = (name: "one" | "two" | "three"): OwnedPath => ({ owner: store, names: [fixedName("copies"), { one: fixedName("one"), two: fixedName("two"), three: fixedName("three") }[name]] });
    expect(await putClaim(at("one"), Uint8Array.of(0xff, 0, 10))).toEqual({ ok: true, value: "claimed" });
    expect([...valueOf(await readKept(at("one"))) ?? []]).toEqual([0xff, 0, 10]);
    mkdirSync(pathOf(at("two")));
    expect(await putClaim(at("two"), "x")).toEqual({ ok: true, value: "taken" });
    expect(readdirSync(join(store.path, "copies")).sort()).toEqual(["one", "two"]);
    chmodSync(join(store.path, "copies"), 0o500);
    expect(await putClaim(at("three"), "x")).toEqual({ ok: false, error: { path: pathOf(at("three")), code: "EACCES" } });
    chmodSync(join(store.path, "copies"), 0o700);
    expect(await putClaim(at("three"), "x")).toEqual({ ok: true, value: "claimed" });
  });
});

describe("TWO-WAYS", () => {
  const STORE = "payload/ts/system/store.ts";
  const FILES = "payload/ts/system/files.ts";
  /** What a file may take of the system's calls for files: what only looks. */
  const LOOKS = ["access", "accessSync", "constants", "existsSync", "lstat", "lstatSync", "readFile", "readFileSync", "readdir", "readdirSync", "readlink", "readlinkSync", "realpath", "realpathSync", "stat", "statSync", "statfs"];
  /** And the two files that change what is on the disk. A lock would need a call that is not here. */
  const CHANGES: Readonly<Record<string, readonly string[]>> = { [STORE]: ["link", "open"], [FILES]: "chmod mkdir rename rm unlink writeFile".split(" ") };
  /** The module, for the planted cases: its name is written nowhere else here, since a test that looks for removals reads this file too. */
  const FS = ["node:f", "s"].join("");

  /** Each way a file of the program could change a kept file, other than by the two. */
  function faults(files: ReadonlyMap<string, string>): readonly string[] {
    const found: string[] = [];
    for (const [path, whole] of files) {
      const text = code(whole);
      const say = (why: string): void => { found.push(`${path}: ${why}`); };
      const { names, readable } = fileCalls(text);
      if (!readable) say(UNREAD);
      for (const name of names) if (!name.startsWith("type ") && !LOOKS.includes(name) && !(CHANGES[path] ?? []).includes(name)) say(`takes ${name}`);
      if (/\bBun\s*\.\s*(?:write|file|openInEditor)\b|\bbun:sqlite\b/.test(text)) say("changes a file by Bun");
      if (path !== STORE && path !== FILES && /\bthroughFreshFile\b/.test(text)) say("puts a file in place itself");
      if (path !== STORE && path !== FILES && /\breplaceFile\b/.test(text) && /\b(?:locate|makeFolder|OwnedPath|OwningFolder|pathOf)\b/.test(text)) say("replaces a file where it also has a place of the store");
    }
    return found;
  }

  test("no file of the program changes a kept file but by adding an entry, by claiming a name, or by replacing a whole file, and none takes a lock", () => {
    const files = sources("payload/ts");
    expect(faults(files)).toEqual([]);
    for (const path of [STORE, FILES]) expect(files.get(path)).toContain(`from "${FS}/promises"`);
    const text = files.get(STORE) ?? "";
    const calls = (pattern: RegExp): number => [...text.matchAll(pattern)].length;
    expect(text).toContain("const AT_THE_END = constants.O_WRONLY | constants.O_APPEND | constants.O_CREAT | constants.O_NOFOLLOW;");
    expect([calls(/\bopen\(path, AT_THE_END,/g), calls(/\bopen\(/g), calls(/\.write\(/g), calls(/\blink\(/g), calls(/\breplaceFile\(/g)]).toEqual([1, 1, 1, 1, 1]);
  });

  const planted: readonly (readonly [string, string, string, string])[] = [
    ["an append of a file's own", "payload/ts/operations/a.ts", `import { appendFile } from "${FS}/promises";\n`, "takes appendFile"],
    ["a file cut down", "payload/ts/system/a.ts", `import { readFile, truncate } from "${FS}/promises";\n`, "takes truncate"],
    ["a file written over", "payload/ts/system/a.ts", `import { writeFileSync } from "${FS}";\n`, "takes writeFileSync"],
    ["a file written over by a second import", "payload/ts/system/a.ts", `import { stat } from "${FS}";\nimport { writeFile } from "${FS}/promises";\n`, "takes writeFile"],
    ["a rename in the store's own file", STORE, `import { link, open, rename } from "${FS}/promises";\n`, "takes rename"],
    ["a file opened elsewhere", "payload/ts/system/a.ts", `import { open } from "${FS}/promises";\n`, "takes open"],
    ["a stream", "payload/ts/system/a.ts", `import { createWriteStream } from "${FS}";\n`, "takes createWriteStream"],
    ["the whole module", "payload/ts/system/a.ts", `import * as fs from "${FS}";\n`, "cannot read"],
    ["the module while running", "payload/ts/system/a.ts", `const fs = await import("${FS}/promises");\n`, "cannot read"],
    ["a write of Bun's", "payload/ts/system/bun.ts", "await Bun.write(path, text);\n", "by Bun"],
    ["a database", "payload/ts/system/bun.ts", 'import { Database } from "bun:sqlite";\n', "by Bun"],
    ["a third way built on the first half of a claim", "payload/ts/system/a.ts", 'import { throughFreshFile } from "./files.ts";\n', "puts a file in place itself"],
    ["a kept file replaced past the store", "payload/ts/operations/a.ts", "const made = await makeFolder(at);\nif (made.ok) await replaceFile(join(made.value, name), text);\n", "a place of the store"],
  ];
  test.each(planted)("it finds %s", (_, path, text, why) => {
    expect(faults(new Map([[path, text]])).filter((one) => one.startsWith(`${path}: `) && one.includes(why))).not.toEqual([]);
  });
  test("it lets pass a file that looks, and one that replaces a file of the person's", () => {
    const text = `// as open and rename do\nimport { constants, readlinkSync, type Stats } from "${FS}";\nimport { readFile } from "${FS}/promises";\nawait replaceFile(start, text);\n`;
    expect(faults(new Map([["payload/ts/operations/a.ts", text]]))).toEqual([]);
  });
});

describe("PLACES", () => {
  test("the three places are made, each its owner's alone, and made again they are the same", async () => {
    const project = world();
    const mask = process.umask(0);
    try {
      const made = valueOf(await makeStore(project));
      const paths = [join(project.folder, ".git/bionic-3"), join(project.folder, ".bionic/state"), join(project.claudeHome, "bionic-3")] as const;
      expect([made.protected, made.state, made.home].map(({ kind, path }) => [kind, path])).toEqual([["protected-store", paths[0]], ["state-folder", paths[1]], ["home-store", paths[2]]]);
      expect(paths.map(modeOf)).toEqual(["700", "700", "700"]);
      expect(await makeStore(project)).toEqual({ ok: true, value: made });
      valueOf(await putEntry(recordAt(made.protected), write(sessionRecord, entryOf(1, 0, [1]))));
      expect(modeOf(pathOf(recordAt(made.protected)))).toBe("600");
    } finally {
      process.umask(mask);
    }
  });

  // ---- what hides the project's folder from git

  const ignoreOf = (project: Project): string => join(project.folder, ".bionic/.gitignore");
  test("where the project had no folder of bionic's, git is told to pass the whole of it over, with a git folder and without", async () => {
    for (const kind of ["git", "no git"] as const) {
      const project = world("no git");
      if (kind === "git") git(project.folder, "init", "-q");
      valueOf(await makeStore(kind === "git" ? { ...project, gitFolder: succeeded(join(project.folder, ".git")) } : project));
      expect([readFileSync(ignoreOf(project), "utf8"), readdirSync(join(project.folder, ".bionic")).sort()]).toEqual(["*\n", [".gitignore", "state"]]);
      if (kind === "no git") git(project.folder, "init", "-q");
      expect(git(project.folder, "status", "--porcelain", "--untracked-files=all")).toBe("");
      // Without the file git shows the folder as new.
      writeFileSync(ignoreOf(project), "");
      expect(git(project.folder, "status", "--porcelain")).toBe("?? .bionic/");
    }
  });
  test("where the folder stood before, what it holds is the person's: a file of other words is left alone, and one that was taken away stays away", async () => {
    for (const text of ["docs/tmp\n", "", null]) {
      const project = world();
      mkdirSync(join(project.folder, ".bionic/docs"), { recursive: true });
      if (text !== null) writeFileSync(ignoreOf(project), text);
      valueOf(await makeStore(project));
      expect({ text, there: readdirSync(join(project.folder, ".bionic")).sort() }).toEqual({ text, there: [...(text === null ? [] : [".gitignore"]), "docs", "state"] });
      if (text !== null) expect(readFileSync(ignoreOf(project), "utf8")).toBe(text);
    }
    // And made again it is left as it stands by then.
    const project = world();
    valueOf(await makeStore(project));
    writeFileSync(ignoreOf(project), "mine\n");
    valueOf(await makeStore(project));
    expect(readFileSync(ignoreOf(project), "utf8")).toBe("mine\n");
  });
  test("of many processes that make the places at once each gets them, and the file is there once and whole", async () => {
    for (let round = 0; round < 3; round += 1) {
      const project = world();
      const processes = await together(project, upTo(20).map((): Work => ({ does: "make" })));
      expect(await Promise.all(processes.map((one) => one.ended))).toEqual(processes.map(() => 0));
      expect([readFileSync(ignoreOf(project), "utf8"), readdirSync(join(project.folder, ".bionic")).sort(), processes.map(({ said }) => said)]).toEqual(["*\n", [".gitignore", "state"], processes.map(() => ["made"])]);
    }
  }, LONG);
  test("where the file cannot be written it is said, and no start after it takes the folder for the person's", async () => {
    const project = world();
    expect(onAFullDisk("makeStore", project)).toEqual({ ok: false, error: { path: ignoreOf(project), code: "EFBIG" } });
    expect(readdirSync(join(project.folder, ".bionic"))).toEqual([]);
    valueOf(await makeStore(project));
    expect(readFileSync(ignoreOf(project), "utf8")).toBe("*\n");
  });
  test("a start that is cut off as it writes the file leaves it to the next one", async () => {
    const project = world();
    mkdirSync(join(project.folder, ".bionic"));
    writeFileSync(`${ignoreOf(project)}.6f6c0d9e-1111-4222-8333-444455556666`, "");
    valueOf(await makeStore(project));
    expect(readFileSync(ignoreOf(project), "utf8")).toBe("*\n");
  });

  // ---- what hides the folder of the worktrees from git

  const excludeOf = (folder: string): string => join(folder, ".git/info/exclude");
  /** A repository of git's own that holds a worktree in this folder, which git shows as new. */
  function withWorktree(at: string, ...how: readonly string[]): string {
    const { folder } = world("no git");
    git(folder, "init", "-q", ...how);
    git(folder, "-c", "user.name=A", "-c", "user.email=a@example.invalid", "commit", "-q", "--allow-empty", "-m", "a");
    git(folder, "worktree", "add", "-q", "--detach", join(folder, at, "one"));
    return folder;
  }
  test("git is told once to pass over the folder of the worktrees, after what the person wrote there, and a name is taken as it stands", async () => {
    for (const at of [".worktrees", "a [b]*?\\ c/.worktrees"]) {
      const folder = withWorktree(at);
      const before = readFileSync(excludeOf(folder), "utf8");
      expect(git(folder, "status", "--porcelain")).not.toBe("");
      expect(await passOverWorktrees(join(folder, ".git"), at)).toEqual(succeeded("added"));
      expect(git(folder, "status", "--porcelain")).toBe("");
      const after = readFileSync(excludeOf(folder), "utf8");
      expect(after.startsWith(before)).toBe(true);
      expect(await passOverWorktrees(join(folder, ".git"), at)).toEqual(succeeded("there"));
      expect(readFileSync(excludeOf(folder), "utf8")).toBe(after);
    }
  });
  test("a last line of the person's that has no end stays whole, a line of theirs that says the same is enough, and a file that is not there is made", async () => {
    const folder = withWorktree(".worktrees");
    writeFileSync(excludeOf(folder), "mine");
    expect(await passOverWorktrees(join(folder, ".git"), ".worktrees")).toEqual(succeeded("added"));
    expect(readFileSync(excludeOf(folder), "utf8").split("\n").filter((line) => line !== "")).toEqual(["mine", "/.worktrees/"]);
    writeFileSync(excludeOf(folder), "a\n/.worktrees/\nb");
    expect(await passOverWorktrees(join(folder, ".git"), ".worktrees")).toEqual(succeeded("there"));
    expect(readFileSync(excludeOf(folder), "utf8")).toBe("a\n/.worktrees/\nb");

    const bare = withWorktree(".worktrees", "--template=");
    expect(await passOverWorktrees(join(bare, ".git"), ".worktrees")).toEqual(failed({ path: excludeOf(bare), code: "ENOENT" }));
    mkdirSync(dirname(excludeOf(bare)));
    expect(await passOverWorktrees(join(bare, ".git"), ".worktrees")).toEqual(succeeded("added"));
    expect(git(bare, "status", "--porcelain")).toBe("");
  });
  test("where the line cannot be written it is said, and nothing is written through a link", async () => {
    const folder = withWorktree(".worktrees");
    chmodSync(excludeOf(folder), 0o400);
    expect(await passOverWorktrees(join(folder, ".git"), ".worktrees")).toEqual(failed({ path: excludeOf(folder), code: "EACCES" }));
    const linked = withWorktree(".worktrees", "--template=");
    const elsewhere = join(linked, "elsewhere");
    writeFileSync(elsewhere, "");
    mkdirSync(dirname(excludeOf(linked)));
    symlinkSync(elsewhere, excludeOf(linked));
    expect(await passOverWorktrees(join(linked, ".git"), ".worktrees")).toEqual(failed({ path: excludeOf(linked), code: "ELOOP" }));
    expect(readFileSync(elsewhere, "utf8")).toBe("");
  });

  test("a project with no git folder has its protected store in the home store, under its key, its owner's alone", async () => {
    const project = world("no git");
    const made = valueOf(await makeStore(project));
    const key = valueOf(projectKey(project.folder));
    expect([made.protected.kind, made.protected.path]).toEqual(["protected-store", join(project.claudeHome, "bionic-3/projects", key)]);
    expect([made.protected.path, dirname(made.protected.path), made.home.path].map(modeOf)).toEqual(["700", "700", "700"]);
    expect(storeOf(project)).toEqual(made.protected);
    valueOf(await putEntry(recordAt(made.protected), write(sessionRecord, entryOf(1, 0, [1]))));
    expect((await recordOf(storeOf(project))).entries).toEqual([entryOf(1, 0, [1])]);
    expect(readdirSync(project.folder)).toEqual([".bionic"]);
  });

  test("a project that gets a git folder in the middle of a run goes on in the store it has", async () => {
    const project = world("no git");
    valueOf(await putEntry(recordAt(storeOf(project)), write(sessionRecord, entryOf(1, 0, [1]))));
    const later: Project = { ...project, gitFolder: succeeded(gitIn(project.folder)) };
    expect(storeOf(later)).toEqual(storeOf(project));
    valueOf(await makeStore(later));
    valueOf(await putEntry(recordAt(storeOf(later)), write(sessionRecord, entryOf(1, 1, [1]))));
    expect((await recordOf(storeOf(later))).entries).toEqual([entryOf(1, 0, [1]), entryOf(1, 1, [1])]);
    expect(existsSync(join(project.folder, ".git/bionic-3"))).toBe(false);
    // And the one in the git folder is the store wherever it stands, whatever lies in the home.
    const other = world();
    valueOf(await makeStore(other));
    mkdirSync(valueOf(protectedStoreInHome(other.claudeHome, valueOf(projectKey(other.folder)))).path, { recursive: true });
    expect(storeOf(other).path).toBe(join(other.folder, ".git/bionic-3"));
  });

  test("where it could not be told whether there is a git folder nothing is opened, and the reason is handed on", async () => {
    const project = world("no git");
    const untold = { ...project, gitFolder: failed({ path: "/a/.git", code: "EACCES" }) };
    for (const said of [protectedStoreOf(untold), await makeStore(untold)]) expect(said).toEqual({ ok: false, error: { path: "/a/.git", code: "EACCES" } });
    expect([readdirSync(project.folder), readdirSync(project.claudeHome)]).toEqual([[], [".claude.json"]]);
  });

  test("where one place has no proof none is made, and where one cannot be made it is said", async () => {
    const project = world();
    for (const [wrong, error] of [
      [{ ...project, gitFolder: succeeded(project.folder) }, { kind: "protected-store", why: "no-proof" }],
      [{ ...project, folder: join(project.folder, "none") }, { kind: "state-folder", why: "absent" }],
      [{ ...project, claudeHome: project.folder }, { kind: "protected-store", why: "no-proof" }],
    ] as const) expect(await makeStore(wrong)).toMatchObject({ ok: false, error });
    expect([readdirSync(project.folder), readdirSync(project.claudeHome)]).toEqual([[".git"], [".claude.json"]]);
    chmodSync(project.claudeHome, 0o500);
    expect(await makeStore(project)).toEqual({ ok: false, error: { path: join(project.claudeHome, "bionic-3"), code: "EACCES" } });
    chmodSync(project.claudeHome, 0o700);
  });

  test("a project's key is one for one folder, by whatever name it is reached, and is not another's of the same name", () => {
    const top = realpathSync(mkdtempSync(join(TMP, "keys-")));
    const names = ["a/project", "b/project", "b/My project (2.0) é", `b/${"x".repeat(200)}`];
    for (const name of names) mkdirSync(join(top, name), { recursive: true });
    symlinkSync(join(top, "a/project"), join(top, "link"));
    const keys = names.map((name) => valueOf(projectKey(join(top, name))));
    expect(keys.map((key) => key.replace(/[0-9a-f]{8}$/, "#"))).toEqual(["project-#", "project-#", "My-project--2-0----#", `${"x".repeat(100)}-#`]);
    expect(new Set(keys).size).toBe(4);
    for (const same of ["link", "a/../a/project", "a/project/"]) expect<string | undefined>(valueOf(projectKey(join(top, same)))).toBe(keys[0]);
    symlinkSync("loop", join(top, "loop"));
    expect(projectKey(join(top, "loop"))).toMatchObject({ ok: false, error: { code: "ELOOP" } });
  });
});

describe("KEPT", () => {
  const NAMES = [fixedName("deep"), fixedName("file.json")] as const;

  test("a single value is put in place whole, over the one before, in a folder that is made for it", async () => {
    const owner = valueOf(await makeStore(world())).state;
    const at: OwnedPath = { owner, names: NAMES };
    for (const text of ["{\"a\":1}\n", "{}\n"]) {
      expect(await putWhole(at, text)).toEqual({ ok: true, value: "written" });
      expect([readFileSync(pathOf(at), "utf8"), modeOf(pathOf(at)), readdirSync(dirname(pathOf(at)))]).toEqual([text, "600", ["file.json"]]);
    }
  });

  test("a copy of a document is kept under its digest once: kept again it is there already, and another document has its own", async () => {
    const store = valueOf(await makeStore(world()));
    const working = { store, clock, over: new AbortController().signal };
    const of = (text: string): OwnedPath => ({ owner: store.protected, names: [fixedName("copies"), documentCopy.digestOf(new TextEncoder().encode(text))] });
    for (const text of ["# One\n", "# One\n", "# Two\n"]) {
      expect(await apply(keepCopy(documentCopy, new TextEncoder().encode(text)), working)).toEqual({ gave: "done" });
      expect([readFileSync(pathOf(of(text)), "utf8"), modeOf(pathOf(of(text)))]).toEqual([text, "600"]);
    }
    expect(readdirSync(dirname(pathOf(of("# One\n")))).length).toBe(2);
  });

  test("a file that is not there, one that holds nothing and one that cannot be read are three answers", async () => {
    const at: OwnedPath = { owner: storeOf(world()), names: NAMES };
    expect(await readKept(at)).toEqual({ ok: true, value: null });
    expect(existsSync(at.owner.path)).toBe(false);
    valueOf(await putWhole(at, ""));
    expect((await readKept(at))).toMatchObject({ ok: true, value: new Uint8Array() });
    chmodSync(pathOf(at), 0);
    expect(await readKept(at)).toEqual({ ok: false, error: { path: pathOf(at), code: "EACCES" } });
  });

  test("nothing is read or written through a link, at the file or above it", async () => {
    const owner = valueOf(await makeStore(world())).protected;
    const outside = mkdtempSync(join(TMP, "outside-"));
    writeFileSync(join(outside, "file.json"), "kept\n");
    const ways = [(at: OwnedPath) => putEntry(at, "x\n"), (at: OwnedPath) => putClaim(at, "x"), (at: OwnedPath) => putWhole(at, "x"), readKept] as const;
    mkdirSync(join(owner.path, "deep"));
    symlinkSync(join(outside, "file.json"), join(owner.path, "deep/file.json"));
    symlinkSync(outside, join(owner.path, "link"));
    for (const names of [NAMES, [fixedName("link"), fixedName("file.json")]]) {
      for (const way of ways) expect(await way({ owner, names })).toMatchObject({ ok: false, error: { why: "link" } });
    }
    expect([readFileSync(join(outside, "file.json"), "utf8"), readdirSync(outside)]).toEqual(["kept\n", ["file.json"]]);
  });

  test("what is no file is not waited for and not written to, and a record its owner closed stays closed", async () => {
    const owner = valueOf(await makeStore(world())).protected;
    const at: OwnedPath = { owner, names: NAMES };
    mkdirSync(join(owner.path, "deep"));
    expect(spawnSync("/usr/bin/mkfifo", [pathOf(at)]).status).toBe(0);
    for (const way of [() => putEntry(at, "x\n"), () => putWhole(at, "x"), () => readKept(at)]) expect(await way()).toEqual({ ok: false, error: { path: pathOf(at), code: "not-a-file" } });
    const record = recordAt(owner);
    valueOf(await putEntry(record, "x\n"));
    chmodSync(pathOf(record), 0o400);
    expect(await putEntry(record, "x\n")).toEqual({ ok: false, error: { path: pathOf(record), code: "EACCES" } });
    expect(readFileSync(pathOf(record), "utf8")).toBe("\nx\n");
  });

  test("the names in a folder come in the order of their bytes, and a link among them is named and not followed", async () => {
    const owner = valueOf(await makeStore(world())).protected;
    const at: OwnedPath = { owner, names: [fixedName("deep")] };
    expect(await namesKept(at)).toEqual({ ok: true, value: [] });
    const outside = mkdtempSync(join(TMP, "outside-"));
    writeFileSync(join(outside, "within"), "");
    mkdirSync(join(owner.path, "deep/b"), { recursive: true });
    for (const name of ["é", "a", "Z", "10", "9", "b/below"]) writeFileSync(join(owner.path, "deep", name), "");
    symlinkSync(outside, join(owner.path, "deep/link"));
    expect(await namesKept(at)).toEqual({ ok: true, value: ["10", "9", "Z", "a", "b", "link", "é"] });
    expect(await namesKept({ owner, names: [] })).toEqual({ ok: true, value: ["deep"] });
  });

  test("no folder is listed that is not owned, that a link leads to, that is a file or that may not be read", async () => {
    const owner = valueOf(await makeStore(world())).protected;
    const outside = realpathSync(mkdtempSync(join(TMP, "outside-")));
    writeFileSync(join(outside, "within"), "");
    for (const path of [outside, dirname(owner.path), "/"]) expect(await namesKept({ owner: { ...owner, path }, names: [] })).toMatchObject({ ok: false, error: { path, why: "no-proof" } });
    symlinkSync(outside, join(owner.path, "link"));
    mkdirSync(join(owner.path, "deep"));
    writeFileSync(join(owner.path, "deep/file.json"), "");
    expect(await namesKept({ owner, names: [fixedName("link")] })).toMatchObject({ ok: false, error: { why: "link" } });
    expect(await namesKept({ owner, names: NAMES })).toEqual({ ok: false, error: { path: join(owner.path, "deep/file.json"), code: "not-a-folder" } });
    chmodSync(join(owner.path, "deep"), 0);
    expect(await namesKept({ owner, names: [fixedName("deep")] })).toEqual({ ok: false, error: { path: join(owner.path, "deep"), code: "EACCES" } });
  });
});
