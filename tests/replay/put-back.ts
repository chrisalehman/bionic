// The world of a recorded call, put back in a folder of this run: every file as it was before the call, and beside it the store the
// converter's changes make. A recording's paths stand in a fixed form, and its digests are of texts in that form. So a text is given this
// world's paths, and the digest of such a text becomes that of the text as it stands here. Git's objects stay as they are, for the name
// of each is a sum of what it holds: the recording's own stand-in of git gives the paths back when it prints one.
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { appendFileSync, chmodSync, existsSync, lstatSync, lutimesSync, mkdirSync, readdirSync, readFileSync, renameSync, statSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { succeeded } from "../../payload/ts/core/result.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import type { Change } from "../../payload/ts/formats/change.ts";
import { type Format, pathOf, write } from "../../payload/ts/formats/format.ts";
import { folderOf } from "../../payload/ts/operations/apply.ts";
import { projectOf } from "../../payload/ts/operations/checkout.ts";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { sandboxFolder } from "../../payload/ts/system/owned.ts";
import { makeStore, type Store } from "../../payload/ts/system/store.ts";
import { commonFolder, main } from "../../tools/ts/record.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { valueOf } from "../support/value-of.ts";
import { type Converted, type Entry, entriesIn, type ReadContent } from "./convert.ts";

/** A run's folder in the recording's form, by which a path of it is known. Its last part is the run's name. */
const RUN = /^\/private(\/var\/folders\/00\/0+\/T\/(bionic-fence\.0+))$/;
/** A folder's path as Claude Code names a folder of its own after it. */
const dashed = (path: string): string => path.replace(/[^A-Za-z0-9]/g, "-");

/**
 * Gives a text of a recording the paths of another run folder. A run's folder stands in a text whole, without `/private`, with a `-` for
 * every character that is no letter or digit, and as its last part alone.
 */
export function pathsOf(fixed: string, run: string): (text: string) => string {
  const [, short = "", name = ""] = RUN.exec(fixed) ?? [];
  if (name === "") throw new Error(`no run folder of a recording: ${fixed}`);
  const here = run.replace(/^\/private/, "");
  return (text) => text.replaceAll(short, () => here).replaceAll(dashed(short), () => dashed(here)).replaceAll(name, () => basename(run));
}

export interface PutBack {
  /** Gives a text of the recording the paths of this world. */
  readonly given: (text: string) => string;
  /** Makes the world what it was before a call, whatever stands in it now. */
  readonly put: (call: { readonly before: string; readonly clock: number }, converted: Converted) => Promise<void>;
  readonly remove: () => Promise<void>;
}

/** What `put` leaves beside the world's own folders: the stand-in programs and what they work with. */
const BESIDE = ["b", "o"];
const isGitsObject = (path: string): boolean => /\/objects\/(?:[0-9a-f]{2}|pack)\//.test(path);

/** A folder for the worlds of one test file's calls, one after the other. `world` is the world's own name in the recording. */
export function putBack(read: ReadContent, fixed: string, world: string, run: string): PutBack {
  const top = join(run, world);
  const given = pathsOf(fixed, run);
  const aside = join(run, "aside");
  mkdirSync(aside, { recursive: true });
  /** The folders as they were listed when they were last put back. */
  let stands: string | null = null;
  /** The digest of each text that was given other paths, by the one the recording knows it by. */
  const digests = new Map<string, string>();
  /** Each listing that was read, by its id, for the worlds of two calls share most of their folders. */
  const known = new Map<string, ReadonlyMap<string, Entry>>();
  const entriesOf = (id: string | null): ReadonlyMap<string, Entry> => {
    if (id === null) return new Map();
    const found = known.get(id) ?? new Map(entriesIn(read(id)).map((one) => [given(one.name), one]));
    known.set(id, found);
    return found;
  };

  // The plugin's folder was cloned from one beside the worlds, whose commits are this repository's own.
  const borrowed = join(run, "g/objects/info");
  mkdirSync(borrowed, { recursive: true });
  writeFileSync(join(borrowed, "alternates"), `${join(commonFolder(ROOT), "objects")}\n`);

  function text(path: string, id: string): Uint8Array {
    const bytes = id === "-" ? new Uint8Array() : read(id);
    if (isGitsObject(path) || bytes.includes(0)) return bytes;
    const before = Buffer.from(bytes).toString("latin1");
    const after = given(before);
    if (after === before) return bytes;
    const here = Buffer.from(after, "latin1");
    digests.set(digestOf(bytes), digestOf(here));
    return here;
  }
  const isOfTime = (ms: number, time: number): boolean => Math.abs(ms - time * 1000) < 0.002;
  /** Undoes what was done since the last call: takes away what no listing names, and lays anew what has another time than it was laid with. */
  function clear(path: string, id: string, time: number | null): void {
    const listed = entriesOf(id);
    // A folder gets another time when a name comes or goes in it, so one that still has its own is not read. To ask for a time costs far
    // less than to open a folder, and a world has hundreds.
    const isAsItWas = time !== null && isOfTime(statSync(path).mtimeMs, time);
    const strange = isAsItWas ? [] : readdirSync(path).filter((name) => !listed.has(name) && (time !== null || !BESIDE.includes(name)));
    for (const name of strange) takeAway(join(path, name));
    for (const [name, entry] of listed) {
      const at = join(path, name);
      const there = lstatSync(at, { throwIfNoEntry: false });
      if (entry.kind === "d" && there?.isDirectory() === true) clear(at, entry.id, entry.time);
      else if (there === undefined || !isOfTime(there.mtimeMs, entry.time)) {
        if (there !== undefined) takeAway(at);
        lay(at, entry, null);
      }
    }
    if (!isAsItWas && time !== null) lutimesSync(path, time, time);
  }
  /** Takes away what stands at a path of this world: a file goes, and a folder is laid aside, to go with the world. */
  function takeAway(path: string): void {
    if (!lstatSync(path).isDirectory()) { unlinkSync(path); return; }
    // A folder that is closed to its owner is not moved.
    chmodSync(path, 0o700);
    renameSync(path, join(aside, randomUUID()));
  }
  /** Lays what an entry says. `had` is what its folder holds already, where it is one. */
  function lay(at: string, { kind, mode, time, id }: Entry, had: string | null): void {
    if (kind === "d") {
      if (had === null) mkdirSync(at);
      else chmodSync(at, 0o700);
      folder(at, id, had);
    } else if (kind === "l") symlinkSync(given(Buffer.from(read(id)).toString()), at);
    else if (kind === "f" || kind === "u") writeFileSync(at, text(at, id));
    else throw new Error(`a recorded folder holds something of the kind ${kind}, which cannot be put back`);
    if (kind !== "l") chmodSync(at, mode);
    lutimesSync(at, time, time);
  }
  function folder(path: string, id: string, had: string | null): void {
    if (id === had) return;
    const [now, before] = [entriesOf(id), entriesOf(had)];
    for (const [name, { kind }] of before) if (now.get(name)?.kind !== kind) takeAway(join(path, name));
    for (const [name, entry] of now) {
      const at = join(path, name);
      const old = before.get(name);
      const same = old?.kind === entry.kind ? old : null;
      if (same?.id === entry.id && same.mode === entry.mode && same.time === entry.time) continue;
      if (same !== null && entry.kind !== "d") takeAway(at);
      lay(at, entry, same?.id ?? null);
    }
  }
  /** Makes the stand-in programs of this world. Where they are there, it sets their clock: the second it is now, and the one it is to them. */
  async function standIns(second: number): Promise<void> {
    const clock = join(top, "o/clock.start");
    if (!existsSync(clock)) {
      if (await main(["stand-ins", top, String(second)]) !== 0) throw new Error("the recording's stand-ins were not made");
      return;
    }
    const [, , ...rest] = readFileSync(clock, "utf8").split("\n");
    writeFileSync(clock, [String(Math.floor(Date.now() / 1000)), String(second), ...rest].join("\n"));
    writeFileSync(join(top, "o/clock"), "");
  }
  /** Writes the files the changes make. Each is a text of its format, so this is no state a core wrote. */
  async function state(store: Store, changes: readonly Change[]): Promise<void> {
    const files = new Map<string, string | Uint8Array>();
    const digestHere = (one: string): string => digests.get(one) ?? one;
    // Every value of an entry is JSON, so its texts are changed there, and nothing else of it can be.
    const here = <Value>(value: Value): Value => JSON.parse(given(JSON.stringify(value)).replaceAll(/\b[0-9a-f]{64}\b/g, digestHere)) as Value;
    const at = (format: Pick<Format, "name" | "place">, ids: Change["ids"]): string => {
      const { owner, names } = pathOf(folderOf(store, format), format.place, here(ids));
      return join(owner.path, ...names);
    };
    for (const change of changes) {
      if (change.change === "add-entry") {
        const path = at(change.format, change.ids);
        files.set(path, `${String(files.get(path) ?? "")}\n${write(change.format, here(change.entry))}`);
      } else if (change.change === "claim-name" || change.change === "replace-value") files.set(at(change.format, change.ids), write(change.format, here(change.value)));
      else if (change.change === "keep-copy") files.set(at(change.format, change.ids), Buffer.from(given(Buffer.from(change.bytes).toString("latin1")), "latin1"));
      else throw new Error(`the converter gave a change that is not put back: ${change.change}`);
    }
    for (const [path, holds] of files) {
      mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
      writeFileSync(path, holds, { mode: 0o600 });
    }
  }

  return {
    given,
    put: async ({ before, clock }, converted) => {
      mkdirSync(top, { recursive: true });
      if (stands !== null) clear(top, stands, null);
      folder(top, before, stands);
      stands = before;
      await standIns(clock);
      // Claude Code has a folder of its own with files of its own before it starts anything, by which the program knows it. A test of
      // the shell may do without.
      mkdirSync(given(converted.claudeHome), { recursive: true });
      appendFileSync(join(given(converted.claudeHome), "history.jsonl"), "");
      const project = projectOf({ project: succeeded(given(converted.project)), claudeHome: succeeded(given(converted.claudeHome)) });
      await state(valueOf(await makeStore(valueOf(project))), converted.changes);
    },
    remove: async () => {
      // What is closed in it is opened first.
      spawnSync("/bin/chmod", ["-R", "u+rwX", run]);
      valueOf(await removeOwned({ owner: valueOf(sandboxFolder(dirname(run), basename(run))), names: [] }));
    },
  };
}
