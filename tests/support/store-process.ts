// A process that changes a store, for the tests that have many of them at once. It is started with what it is to do and where the
// places are, says "ready", and begins at the first line it is given. What it did it says line by line, each once it is done, so
// whoever reads that can end it in the middle of its work.
import { writeSync } from "node:fs";
import { createInterface } from "node:readline";
import { readJson } from "../../payload/ts/claude-code/protocol.ts";
import { type Id, type OwningFolder, parseId } from "../../payload/ts/core/ids.ts";
import { type Result, succeeded } from "../../payload/ts/core/result.ts";
import { parseTimestamp } from "../../payload/ts/core/time.ts";
import { closeOutCall } from "../../payload/ts/formats/claims/close-out-call.ts";
import { pathOf, read, write } from "../../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { absolutePath, fitted, flag, listOf, members, orNull, type ValueOf, variants, wholeNumber } from "../../payload/ts/formats/shape.ts";
import { putClaim, putEntry, protectedStoreOf, readKept } from "../../payload/ts/system/store.ts";

const order = members({
  /** Where the store lies. The git folder is null where there is none. */
  project: members({ folder: absolutePath, gitFolder: orNull(absolutePath), claudeHome: absolutePath }),
  work: variants("does", {
    /** Adds so many entries and says the number of each. They are filled to these lengths in turn. One that is to be killed waits for it at the end. */
    "add": { writer: wholeNumber, entries: wholeNumber, fillings: listOf(wholeNumber), waits: flag },
    /** Reads the record until it is given a line, and says what each reading found: how many entries, and the damaged lines. */
    "watch": {},
    /** Tries for the name of each count it is given and says what came of it, and whose the name is, which it reads at once. */
    "claim": { writer: wholeNumber },
    /** Claims so many names, one after the other, and waits to be killed. */
    "claim-on": { writer: wholeNumber, names: wholeNumber },
  }),
});
export type Order = ValueOf<typeof order>;
export type Work = Order["work"];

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

/** In one write, so that nothing it says is cut by its end. */
const say = (line: string): void => { writeSync(1, `${line}\n`); };

async function main({ project, work }: Order): Promise<void> {
  const store = valueOf(protectedStoreOf({ ...project, gitFolder: succeeded(project.gitFolder) }));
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
        say(`${found.entries.length} ${JSON.stringify(found.damaged)}`);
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
if (import.meta.main) await main(valueOf(fitted(order, valueOf(readJson(process.argv[2] ?? "")))));
