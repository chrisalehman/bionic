// A process that changes a store, for the tests that have many of them at once. It is started with what it is to do and where the
// places are, says "ready", and begins at the first line it is given. What it did it says line by line, each once it is done, so
// whoever reads that can end it in the middle of its work.
import { writeSync } from "node:fs";
import { createInterface } from "node:readline";
import { type Id, type OwningFolder, parseId } from "../../payload/ts/core/ids.ts";
import type { Result } from "../../payload/ts/core/result.ts";
import { parseTimestamp } from "../../payload/ts/core/time.ts";
import { closeOutCall } from "../../payload/ts/formats/claims/close-out-call.ts";
import { pathOf, read, write } from "../../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { putClaim, putEntry, type Project, protectedStoreOf, readKept } from "../../payload/ts/system/store.ts";

export type Work =
  /** Adds so many entries and says the number of each. They are filled to these lengths in turn. One that is to be killed waits for it at the end. */
  | { readonly does: "add"; readonly writer: number; readonly entries: number; readonly fillings: readonly number[]; readonly waits: boolean }
  /** Reads the record until it is given a line, and says what each reading found. */
  | { readonly does: "watch" }
  /** Tries for the name of each count it is given and says what came of it, and where the name was taken whose it is, which it reads at once. */
  | { readonly does: "claim"; readonly writer: number }
  /** Claims so many names, one after the other, and waits to be killed. */
  | { readonly does: "claim-on"; readonly writer: number; readonly names: number };
export interface Order {
  readonly project: Project;
  readonly work: Work;
}

export function valueOf<T>(result: Result<T, unknown>): T {
  if (!result.ok) throw new Error(`this case is built from an error: ${JSON.stringify(result.error)}`);
  return result.value;
}
const idOf = <const Kind extends string>(kind: Kind, text: string): Id<Kind> => valueOf(parseId(kind, text));

export const SESSION = idOf("session", "session-1");
export const RUN = idOf("run", "run-1");
export const recordAt = (store: OwningFolder): ReturnType<typeof pathOf> => pathOf(store, sessionRecord.place, { session: SESSION });
export const claimAt = (store: OwningFolder, count: number): ReturnType<typeof pathOf> => pathOf(store, closeOutCall.place, { run: RUN, "close-out": idOf("close-out", String(count)) });

const at = valueOf(parseTimestamp("2027-01-01T00:00:00Z"));
const core = (writer: number): SessionEntry["core"] => ({ pid: writer, startedAt: at });

/** An entry that shows by itself whether it is whole and whose it is: it is filled with a letter of its writer's. */
export const entryOf = (writer: number, number: number, fillings: readonly number[]): SessionEntry => ({
  at, core: core(writer), session: SESSION, call: null, override: null,
  entry: { kind: "told", what: `${writer}:${number}`, about: String.fromCharCode(97 + writer).repeat(fillings[number % fillings.length] ?? 0) },
});
export const claimText = (writer: number, count: number): string => write(closeOutCall, { at, core: core(writer), session: SESSION, call: idOf("tool-call", `${writer}-${count}`) });

const isOrder = (given: unknown): given is Order => typeof given === "object" && given !== null && "project" in given && "work" in given;

/** In one write, so that nothing it says is cut by its end. */
const say = (line: string): void => { writeSync(1, `${line}\n`); };

async function main(given: unknown): Promise<void> {
  if (!isOrder(given)) throw new Error("this is no order");
  const { project, work } = given;
  const store = valueOf(protectedStoreOf(project));
  const lines = createInterface({ input: process.stdin })[Symbol.asyncIterator]();
  say("ready");
  await lines.next();

  switch (work.does) {
    case "add":
      for (let number = 0; number < work.entries; number += 1) {
        valueOf(await putEntry(recordAt(store), write(sessionRecord, entryOf(work.writer, number, work.fillings))));
        say(String(number));
      }
      if (work.waits) await lines.next();
      break;
    case "watch": {
      let over = false;
      void lines.next().then(() => { over = true; });
      // The last look begins once every writer has ended.
      for (let last = false; !last;) {
        last = over;
        const found = valueOf(read(sessionRecord, await readKept(recordAt(store))));
        say(JSON.stringify({ entries: found.entries.length, damaged: found.damaged }));
      }
      break;
    }
    case "claim":
      for (let line = await lines.next(); line.done !== true; line = await lines.next()) {
        const count = Number(line.value);
        const gave = valueOf(await putClaim(claimAt(store, count), claimText(work.writer, count)));
        const file = valueOf(read(closeOutCall, await readKept(claimAt(store, count))));
        say(`${count} ${gave} ${file.found ? file.value.core.pid : "by nobody"}`);
      }
      break;
    case "claim-on":
      for (let count = 1; count <= work.names; count += 1) say(`${count} ${valueOf(await putClaim(claimAt(store, count), claimText(work.writer, count)))}`);
      await lines.next();
  }
  process.exit(0);
}
if (import.meta.main) await main(JSON.parse(process.argv[2] ?? "null"));
