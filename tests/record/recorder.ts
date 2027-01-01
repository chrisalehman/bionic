// The recorder under test and its recordings, for the tests of tools/record.
import { afterAll, expect } from "bun:test";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { appendFileSync, cpSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { deflateSync, inflateSync } from "node:zlib";
import { ROOT } from "../../tools/ts/sandbox.ts";

export const RECORD = join(ROOT, "tools/record");
export const COMMIT = readFileSync(join(RECORD, "COMMIT"), "utf8").trim();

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

/** What a test file makes its recordings with. */
export interface Workshop {
  readonly TMP: string;
  /** A recording of the test files named, in a folder of its own. */
  readonly record: (name: string, tools: string, tests: readonly string[], env?: Readonly<Record<string, string>>) => string;
  /** A new repository that holds the recorder, for a test that changes one of its files. The check of the sandbox stays the tree's own: it tries to write where it stands. */
  readonly repository: (name: string) => string;
  /** A copy of a recording, to plant a difference in. */
  readonly copy: (name: string, from: string) => string;
}
/** A folder for one test file, gone when that file ends: Bun keeps a module from one test file to the next, so none is shared. */
export function workshop(): Workshop {
  const TMP = realpathSync(mkdtempSync(join(tmpdir(), "record-")));
  afterAll(() => {
    spawnSync("/bin/chmod", ["-R", "u+rwX", TMP]);
    rmSync(TMP, { recursive: true, force: true });
  });
  function record(name: string, tools: string, tests: readonly string[], env: Readonly<Record<string, string>> = {}): string {
    const keep = join(TMP, name);
    mkdirSync(keep);
    const heard = start(tools, tests, { BIONIC_SANDBOX_KEEP: keep, ...env });
    const made = readdirSync(keep).find((one) => one.startsWith("recording."));
    if (heard.rc !== 0 || made === undefined) throw new Error(`the recorder ended with ${String(heard.rc)}: ${heard.err}`);
    return join(keep, made);
  }
  function repository(name: string): string {
    const repo = join(TMP, name);
    expect(spawnSync("git", ["init", "-q", repo]).status).toBe(0);
    cpSync(RECORD, join(repo, "tools/record"), { recursive: true });
    mkdirSync(join(repo, "tests"));
    symlinkSync(join(ROOT, "tests/preload.ts"), join(repo, "tests/preload.ts"));
    return repo;
  }
  function copy(name: string, from: string): string {
    const to = join(TMP, name);
    cpSync(from, to, { recursive: true });
    return to;
  }
  return { TMP, record, repository, copy };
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
export function replace(made: string, name: string, at: number, change: (line: string) => string | undefined): void {
  const all = lines(join(made, "calls", `${name}.jsonl`)).flatMap((line, i) => (i === at ? (change(line) ?? []) : line));
  writeFileSync(join(made, "calls", `${name}.jsonl`), all.map((line) => `${line}\n`).join(""));
}
