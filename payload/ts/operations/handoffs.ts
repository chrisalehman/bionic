// A handoff page as a session hands it in: which run its head names, and how that run stands. What follows from it is for the rules.
import { succeeded } from "../core/result.ts";
import type { HandedPage } from "../domain/close-out/handoff.ts";
import { isPutOff } from "../domain/close-out/put-off.ts";
import type { ReadingOfRun } from "../domain/run/rules.ts";
import type { RunState } from "../domain/run/types.ts";
import { renderedDocument } from "../formats/documents/rendered-document.ts";
import { read } from "../formats/format.ts";
import { readBytes } from "../system/files.ts";
import { standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { known } from "./checkout.ts";
import { tried } from "./kept.ts";
import { runNamed } from "./runs.ts";

export type Handed =
  /** The run is null where the page names none, or one this project does not hold. */
  | { readonly page: HandedPage; readonly run: RunState | null }
  /** The page names a run that is not closed as far as is known, and what it rests on cannot be read. */
  | { readonly unread: ReadingOfRun };

/** The page at a path. A link is no page, and neither is what is there and is no file. */
export async function handedPage(file: string, store: Store): Promise<Handed> {
  const bytes = await tried(bytesAt(file));
  if (!bytes.ok) return { page: { file, page: { cause: bytes.error } }, run: null };
  if (bytes.value === null) return { page: { file, page: "no-file" }, run: null };
  const found = read(renderedDocument, succeeded(bytes.value));
  const head = found.ok && found.value.found ? found.value.value.head : null;
  if (head?.document !== "handoff") return { page: { file, page: "other-form" }, run: null };
  const { run } = head;
  if (run === null) return { page: { file, page: { run, closed: null, isParked: false, isPlanThere: false } }, run: null };

  const kept = await runNamed(run, store);
  if (kept.is === "not-read") return { unread: kept.reading };
  const [state, plan] = kept.is === "read" ? [kept.run, kept.plan] : [null, null];
  return { page: { file, page: { run, closed: state?.closed?.how ?? null, isParked: plan !== null && isPutOff(plan), isPlanThere: plan !== null } }, run: state };
}
const bytesAt = async (file: string): Promise<Uint8Array | null> => (known(standing(file))?.isFile() === true ? known(await readBytes(file)) : null);
