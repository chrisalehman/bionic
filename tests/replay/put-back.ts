// The world of a recorded call, put back in a folder of this run: every file as it was before the call, and beside it the store the
// converter's changes make. A recording's paths stand in a fixed form, and its digests are of texts in that form. So a text is given this
// world's paths, and the digest of such a text becomes that of the text as it stands here. Git's objects stay as they are, for the name
// of each is a sum of what it holds: the recording's own stand-in of git gives the paths back when it prints one.
import { spawnSync } from "node:child_process";
import { appendFileSync, chmodSync, lutimesSync, mkdirSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { succeeded } from "../../payload/ts/core/result.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import type { Change } from "../../payload/ts/formats/change.ts";
import { type Format, pathOf, write } from "../../payload/ts/formats/format.ts";
import { folderOf } from "../../payload/ts/operations/apply.ts";
import { projectOf } from "../../payload/ts/operations/checkout.ts";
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
  readonly remove: () => void;
}

/** What `put` leaves beside the world's own folders: the stand-in programs and what they work with. */
const BESIDE = ["b", "o"];
const isGitsObject = (path: string): boolean => /\/objects\/(?:[0-9a-f]{2}|pack)\//.test(path);

/** A folder for the worlds of one test file's calls, one after the other. `world` is the world's own name in the recording. */
export function putBack(read: ReadContent, fixed: string, world: string, run: string): PutBack {
  const top = join(run, world);
  const given = pathsOf(fixed, run);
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
  /** Takes away what no listing names: what the core wrote, and what it wrote there before. */
  function clear(path: string, id: string, time: number | null): void {
    const listed = entriesOf(id);
    const all = readdirSync(path, { withFileTypes: true });
    const strange = all.filter(({ name }) => !listed.has(name) && (time !== null || !BESIDE.includes(name)));
    for (const { name } of strange) remove(join(path, name));
    for (const { name } of all) {
      const entry = listed.get(name);
      if (entry?.kind === "d") clear(join(path, name), entry.id, entry.time);
    }
    if (strange.length > 0 && time !== null) lutimesSync(path, time, time);
  }
  function remove(path: string): void {
    try {
      rmSync(path, { recursive: true, force: true });
    } catch {
      // A folder that is closed to its owner is opened first. What still stands then is an error.
      spawnSync("/bin/chmod", ["-R", "u+rwX", path]);
      rmSync(path, { recursive: true, force: true });
    }
  }
  function folder(path: string, id: string, had: string | null): void {
    if (id === had) return;
    const [now, before] = [entriesOf(id), entriesOf(had)];
    for (const [name, { kind }] of before) if (now.get(name)?.kind !== kind) remove(join(path, name));
    for (const [name, entry] of now) {
      const at = join(path, name);
      const { kind, mode, time, id: holds } = entry;
      const old = before.get(name);
      const same = old?.kind === kind ? old : null;
      if (same?.id === holds && same.mode === mode && same.time === time) continue;
      if (kind === "d") {
        if (same === null) mkdirSync(at);
        else chmodSync(at, 0o700);
        folder(at, holds, same?.id ?? null);
      } else {
        if (same !== null) remove(at);
        if (kind === "l") symlinkSync(given(Buffer.from(read(holds)).toString()), at);
        else if (kind === "f" || kind === "u") writeFileSync(at, text(at, holds));
        else throw new Error(`a recorded folder holds something of the kind ${kind}, which cannot be put back`);
      }
      if (kind !== "l") chmodSync(at, mode);
      lutimesSync(at, time, time);
    }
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
      if (await main(["stand-ins", top, String(clock)]) !== 0) throw new Error("the recording's stand-ins were not made");
      // Claude Code has a folder of its own with files of its own before it starts anything, by which the program knows it. A test of
      // the shell may do without.
      mkdirSync(given(converted.claudeHome), { recursive: true });
      appendFileSync(join(given(converted.claudeHome), "history.jsonl"), "");
      const project = projectOf({ project: succeeded(given(converted.project)), claudeHome: succeeded(given(converted.claudeHome)) });
      await state(valueOf(await makeStore(valueOf(project))), converted.changes);
    },
    remove: () => remove(run),
  };
}
