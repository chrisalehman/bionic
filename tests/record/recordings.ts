// The recorder under test and two recordings it made, for the tests of tools/record. Two old test files stand for all of them:
// log.test.sh, whose calls hold no field that cannot repeat, and doctor.test.sh, whose do.
import { expect } from "bun:test";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { appendFileSync, cpSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { deflateSync, inflateSync } from "node:zlib";
import { ROOT } from "../../tools/ts/sandbox.ts";

export const RECORD = join(ROOT, "tools/record");
export const COMMIT = readFileSync(join(RECORD, "COMMIT"), "utf8").trim();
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
export function start(tools: string, words: readonly string[], env: Readonly<Record<string, string>> = {}): Heard {
  const ran = spawnSync("/bin/bash", [join(tools, "record.sh"), ...words], {
    cwd: ROOT, env: { ...process.env, BIONIC_WORKSHOP_BUN: process.execPath, ...env }, encoding: "utf8", maxBuffer: 1 << 28,
  });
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

/** A new repository that holds the recorder, for a test that changes one of its files. The check of the sandbox stays the tree's own: it tries to write where it stands. */
export function repository(name: string): string {
  const repo = join(TMP, name);
  expect(spawnSync("git", ["init", "-q", repo]).status).toBe(0);
  cpSync(RECORD, join(repo, "tools/record"), { recursive: true });
  mkdirSync(join(repo, "tests"));
  symlinkSync(join(ROOT, "tests/preload.ts"), join(repo, "tests/preload.ts"));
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
export function content(made: string, id: string): string {
  const at = lines(join(made, "objects.idx")).find((one) => one.startsWith(id))?.split(" ").map(Number);
  if (at?.[1] === undefined || at[2] === undefined) throw new Error(`no content ${id}`);
  return inflateSync(readFileSync(join(made, "objects")).subarray(at[1], at[1] + at[2])).toString("latin1");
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
