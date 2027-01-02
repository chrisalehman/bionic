// A handoff page as a session hands it in: which run its head names, and how that run stands. What follows from it is for the rules.
import type { HandedPage } from "../domain/close-out/handoff.ts";
import { isPutOff } from "../domain/close-out/put-off.ts";
import type { ReadingOfRun } from "../domain/run/rules.ts";
import type { RunState } from "../domain/run/types.ts";
import { runBegun } from "../formats/claims/run-begun.ts";
import { renderedDocument } from "../formats/documents/rendered-document.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { read } from "../formats/format.ts";
import { readBytes } from "../system/files.ts";
import { standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { failsOnUnread, tried, valueAt } from "./kept.ts";
import { runOf } from "./runs.ts";

export type Handed =
  /** The run is null where the page names none, or one this project does not hold. */
  | { readonly page: HandedPage; readonly run: RunState | null }
  /** The page names a run that is not closed as far as is known, and what it rests on cannot be read. */
  | { readonly unread: ReadingOfRun };

/** The page at a path. A link is no page, and neither is what is there and is no file. */
export async function handedPage(file: string, store: Store): Promise<Handed> {
  if (!isFile(file)) return { page: { file, page: "no-file" }, run: null };
  const found = read(renderedDocument, await readBytes(file));
  const head = found.ok && found.value.found ? found.value.value.head : null;
  if (head?.document !== "handoff") return { page: { file, page: "other-form" }, run: null };
  const { run } = head;
  if (run === null) return { page: { file, page: { run, closed: null, isParked: false, isPlanThere: false } }, run: null };

  const [begun, kept] = await Promise.all([tried(valueAt(runBegun, { run }, store, failsOnUnread)), tried(runOf(run, store))]);
  const plan = begun.ok ? await planAt(begun.value?.plan ?? null) : "not-read";
  if (!kept.ok) return { unread: { run, record: "not-read", plan: typeof plan === "string" ? plan : "read" } };
  const closed = kept.value?.closed?.how ?? null;
  if (plan === "not-read" && closed === null) return { unread: { run, record: "read", plan } };
  const document = typeof plan === "string" ? null : plan;
  return { page: { file, page: { run, closed, isParked: document !== null && isPutOff(document), isPlanThere: document !== null } }, run: kept.value };
}

function isFile(path: string): boolean {
  const there = standing(path);
  return there.ok && there.value?.isFile() === true;
}
async function planAt(path: string | null): Promise<WrittenDocument | "absent" | "not-read"> {
  if (path === null) return "absent";
  const found = readWrittenDocument(await readBytes(path));
  if (!found.ok) return "not-read";
  return found.value.found ? found.value.value : "absent";
}
