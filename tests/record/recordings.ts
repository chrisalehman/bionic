// The recorder under test and two recordings it made, for the tests of tools/record. Two old test files stand for all of them:
// log.test.sh, whose calls hold no field that cannot repeat, and doctor.test.sh, whose do.
import { expect } from "bun:test";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { appendFileSync, closeSync, cpSync, existsSync, mkdirSync, mkdtempSync, openSync, readdirSync, readFileSync, readSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { deflateSync, inflateSync } from "node:zlib";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";

export const RECORD = join(ROOT, "tools/record");
export const COMMIT = FINAL_BUILD;
/** Where the tests of the recorder work. It goes with the run's own folder, for no test file can tell that it is the last to need it. */
export const TMP = realpathSync(mkdtempSync(join(tmpdir(), "record-")));
/** Opens what a test left closed in that folder, so that it can be removed. Each test file calls it at its end. */
export function unlock(): void {
  spawnSync("/bin/chmod", ["-R", "u+rwX", TMP]);
}

export interface Heard {
  readonly rc: number | null;
  readonly out: string;
  readonly err: string;
}
/** Starts the recorder with the lists, the named commit and the Perl of `tools`: by its one command where they are the tree's own. */
export function start(tools: string, words: readonly string[], env: Readonly<Record<string, string>> = {}): Heard {
  const entry = join(ROOT, "tools/ts/record.ts");
  const other = `import { main } from ${JSON.stringify(entry)}; process.exit(await main(${JSON.stringify(words)}, ${JSON.stringify(dirname(dirname(tools)))}));`;
  const ran = spawnSync(process.execPath, tools === RECORD ? [entry, ...words] : ["-e", other], { cwd: ROOT, env: { ...process.env, ...env }, encoding: "utf8", maxBuffer: 1 << 28 });
  return { rc: ran.status, out: ran.stdout, err: ran.stderr };
}

/** A recording of the test files named, in a folder of its own. */
export function record(name: string, tools: string, tests: readonly string[], env: Readonly<Record<string, string>> = {}): string {
  const keep = join(TMP, name);
  mkdirSync(keep);
  const heard = start(tools, tests, { BIONIC_SANDBOX_KEEP: keep, ...env });
  const made = readdirSync(keep).find((one) => one.startsWith("recording."));
  if (heard.rc !== 0 || made === undefined) throw new Error(`the recorder ended with ${String(heard.rc)}: ${heard.err}`);
  return join(keep, made);
}

/** A new repository that holds the recorder's folder, for a test that changes one of its files, and borrows this one's commits. */
export function repository(name: string): string {
  const repo = join(TMP, name);
  expect(spawnSync("git", ["init", "-q", repo]).status).toBe(0);
  const own = spawnSync("git", ["rev-parse", "--path-format=absolute", "--git-common-dir"], { cwd: ROOT, encoding: "utf8" }).stdout.trim();
  writeFileSync(join(repo, ".git/objects/info/alternates"), `${own}/objects\n`);
  cpSync(RECORD, join(repo, "tools/record"), { recursive: true });
  return repo;
}

// ---- reading a recording

export interface Call {
  readonly line: string;
  readonly commit: string | undefined;
  readonly door: string;
  readonly out: string;
  readonly after: string;
}
export function lines(path: string): readonly string[] {
  return readFileSync(path, "utf8").split("\n").filter((one) => one !== "");
}
export function field(line: string, pattern: RegExp): string {
  const found = pattern.exec(line)?.[1];
  if (found === undefined) throw new Error(`no ${pattern.source} in ${line.slice(0, 200)}`);
  return found;
}
export function calls(made: string, name: string): readonly Call[] {
  return lines(join(made, "calls", `${name}.jsonl`)).map((line) => ({
    line, commit: /"commit":"([0-9a-f]+)"/.exec(line)?.[1], door: field(line, /"door":"([^"]+)"/),
    out: field(line, /"out":\{"id":"([0-9a-f]{40})"/), after: field(line, /"after":"([0-9a-f]{40})"/),
  }));
}
export interface Contents {
  readonly ids: readonly string[];
  readonly read: (id: string) => Buffer;
}
/** The contents of a recording as they stand now. The index is read once and each content from its own place, for a store holds too much to be read again for each. */
export function contentsOf(made: string): Contents {
  const index = join(made, "objects.idx");
  const places = new Map((existsSync(index) ? lines(index) : []).map((line) => line.split(" ")).map(([id = "", from, length]) => [id, { from: Number(from), length: Number(length) }]));
  return {
    ids: [...places.keys()],
    read: (id) => {
      const place = places.get(id);
      if (place === undefined) throw new Error(`no content ${id}`);
      const deflated = Buffer.alloc(place.length);
      const store = openSync(join(made, "objects"), "r");
      try {
        readSync(store, deflated, 0, place.length, place.from);
      } finally {
        closeSync(store);
      }
      return inflateSync(deflated);
    },
  };
}
export const content = (made: string, id: string): string => contentsOf(made).read(id).toString("latin1");
/** The files of a recording that hold a text, and the contents that do, each by its id. */
export function holding(made: string, text: string): readonly string[] {
  const files = readdirSync(made, { recursive: true, withFileTypes: true }).filter((one) => one.isFile()).map((one) => join(one.parentPath, one.name));
  const contents = contentsOf(made);
  return [
    ...files.filter((path) => readFileSync(path).includes(text)).map((path) => path.slice(made.length + 1)),
    ...contents.ids.filter((id) => contents.read(id).includes(text)),
  ];
}
/** Puts a content in a recording as finish.pl does, and gives its id. */
export function put(made: string, text: string): string {
  const id = createHash("sha1").update(text, "latin1").digest("hex");
  const deflated = deflateSync(Buffer.from(text, "latin1"));
  const from = readFileSync(join(made, "objects")).length;
  appendFileSync(join(made, "objects"), deflated);
  appendFileSync(join(made, "objects.idx"), `${id} ${from} ${deflated.length}\n`);
  return id;
}
/** The calls of a recording that do not name the commit. */
export function unnamed(made: string): readonly string[] {
  return readdirSync(join(made, "calls")).flatMap((file) => calls(made, file.replace(".jsonl", "")).filter((one) => one.commit !== COMMIT).map((one) => `${file}: ${one.door}`));
}

export let first = "";
export let second = "";
/** The two recordings of one commit that the tests compare. Bun keeps this file from one test file to the next, so they are made once in a run. */
export function recordTwice(): void {
  if (second !== "") return;
  first = record("first", RECORD, ["log.test.sh", "doctor.test.sh"]);
  second = record("second", RECORD, ["log.test.sh", "doctor.test.sh"]);
}

/** A copy of a recording, to plant a difference in. */
export function copy(name: string, from: string = first): string {
  const to = join(TMP, name);
  cpSync(from, to, { recursive: true });
  return to;
}
export function replace(made: string, name: string, at: number, change: (line: string) => string | undefined): void {
  const all = lines(join(made, "calls", `${name}.jsonl`)).flatMap((line, i) => (i === at ? (change(line) ?? []) : line));
  writeFileSync(join(made, "calls", `${name}.jsonl`), all.map((line) => `${line}\n`).join(""));
}
