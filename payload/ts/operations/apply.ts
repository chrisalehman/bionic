// The last of the three steps of an operation: the changes a pure function gave are carried out here and nowhere else, each by what its
// kind asks of the store.
import type { OwningFolder } from "../core/ids.ts";
import type { Change, ChangeResult } from "../formats/change.ts";
import { type Format, pathOf, type StorePlace, write } from "../formats/format.ts";
import type { Clock } from "../system/clock.ts";
import { removeOwned } from "../system/files.ts";
import { putClaim, putEntry, putWhole, type Store } from "../system/store.ts";

/** What the program gives to whatever it runs, the same for every call and every event. */
export interface Means {
  readonly clock: Clock;
  readonly store: Store;
}
/** What an operation works with. */
export interface Working extends Means {
  /** Aborted when the answer is no longer wanted. The operation then stops what it started. */
  readonly over: AbortSignal;
}

/**
 * Carries out one change, and says what came of it. Once the answer is no longer wanted nothing is changed any more: whoever asked has
 * gone on without it, and would not know of the change.
 */
export async function apply(change: Change, { store, over }: Working): Promise<ChangeResult> {
  if (over.aborted) return { gave: "failed", why: "no longer wanted" };
  switch (change.change) {
    case "add-entry": {
      const { format, ids, entry } = change;
      const put = await putEntry(pathOf(folderOf(store, format), format.place, ids), write(format, entry));
      return put.ok ? { gave: "done" } : { gave: "failed", why: faultOf(put.error) };
    }
    case "claim-name": {
      const { format, ids, value } = change;
      const put = await putClaim(pathOf(folderOf(store, format), format.place, ids), write(format, value));
      if (!put.ok) return { gave: "failed", why: faultOf(put.error) };
      return { gave: put.value === "claimed" ? "done" : "name-taken" };
    }
    // Two that put a file at once leave one of them whole, the one that came last. Nobody meets a part of either.
    case "replace-value": return inPlace(store, change, write(change.format, change.value));
    case "write-document": return inPlace(store, change, write(change.format, change.document));
    // What another one took away first is gone all the same. A value that was put there meanwhile is a new one, and it stays.
    case "clear-value": case "clear-folder": {
      const { format, ids } = change;
      const { owner, names } = pathOf(folderOf(store, format), format.place, ids);
      const gone = await removeOwned({ owner, names: change.change === "clear-folder" ? names.slice(0, -1) : names });
      return gone.ok || ("code" in gone.error && gone.error.code === "ENOENT") ? { gave: "done" } : { gave: "failed", why: faultOf(gone.error) };
    }
    // Its name is made from its bytes, so one that is there already is this very copy.
    case "keep-copy": {
      const { format, bytes } = change;
      const put = await putClaim(pathOf(folderOf(store, format), format.place, { digest: format.digestOf(bytes) }), bytes);
      return put.ok ? { gave: "done" } : { gave: "failed", why: faultOf(put.error) };
    }
    default: throw new Error(`nothing carries out a change of the kind ${change.change}`);
  }
}

async function inPlace(store: Store, { format, ids }: Extract<Change, { readonly change: "replace-value" | "write-document" }>, text: string): Promise<ChangeResult> {
  const put = await putWhole(pathOf(folderOf(store, format), format.place, ids), text);
  return put.ok ? { gave: "done" } : { gave: "failed", why: faultOf(put.error) };
}

/** The folder of the store in which the files of a format lie. */
export function folderOf(store: Store, { name, place }: Pick<Format, "name" | "place">): OwningFolder {
  const folders: Readonly<Record<StorePlace, OwningFolder | null>> = { "protected-store": store.protected, "state-folder": store.state, "home-store": store.home, "record-folder": null };
  const folder = folders[place.in];
  if (folder === null) throw new Error(`no ${name} is kept in the ${place.in}`);
  return folder;
}

/** What went wrong with a file, in the system's own name for it or bionic's, and where. */
const faultOf = (fault: { readonly path: string; readonly code?: string | null; readonly why?: string }): string => `${fault.code ?? fault.why ?? "unknown"}, at ${fault.path}`;
