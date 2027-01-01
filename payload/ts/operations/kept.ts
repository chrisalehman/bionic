// The reading of the protected store, for an operation that gathers what its rules rest on. Whoever asked is told what could not be read
// whole, and says whether anything is given then.
import { type IdsOf, type NotRead, type OneUseFormat, pathOf, read, type RecordFormat } from "../formats/format.ts";
import type { NotOwned } from "../system/owned.ts";
import type { Unread } from "../system/paths.ts";
import { readKept, type Store } from "../system/store.ts";

/** A file of the store that could not be read whole, by its names there, with the reason or the first line that is damaged. */
export interface NotWhole {
  readonly file: string;
  readonly found: string | { readonly damagedLine: number };
}
/** Told of each file that could not be read whole. Where it throws, nothing is given; where it does not, the rest is read on. */
export type OnUnread = (one: NotWhole) => void;
/** For whoever rests on the whole of it, and so can do nothing with a part. */
export const failsOnUnread: OnUnread = ({ file, found }) => {
  throw new Error(typeof found === "string" ? `${file} was not read: ${found}` : `${file} is damaged at line ${found.damagedLine}`);
};
export const why = (fault: NotRead | NotOwned | Unread): string => ("why" in fault ? fault.why : fault.code);

/** The entries of a record. What could not be read of it is told of; what is sound of it is given. */
export async function recordAt<T, Kind extends string>(format: RecordFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, store: Store, unread: OnUnread): Promise<readonly T[]> {
  const at = pathOf(store.protected, format.place, ids);
  const record = read(format, await readKept(at));
  if (!record.ok) {
    unread({ file: at.names.join("/"), found: why(record.error) });
    return [];
  }
  const [damaged] = record.value.damaged;
  if (damaged !== undefined) unread({ file: at.names.join("/"), found: { damagedLine: damaged.line } });
  return record.value.entries;
}

/** What a one-use file holds, and null where there is none. */
export async function valueAt<T, Kind extends string>(format: OneUseFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, store: Store, unread: OnUnread): Promise<T | null> {
  const at = pathOf(store.protected, format.place, ids);
  const file = read(format, await readKept(at));
  if (file.ok) return file.value.found ? file.value.value : null;
  unread({ file: at.names.join("/"), found: why(file.error) });
  return null;
}

/** What was found under each id, without those under which nothing was. */
export async function valuesOf<Key, T>(ids: readonly Key[], at: (id: Key) => Promise<T | null>): Promise<ReadonlyMap<Key, T>> {
  const found = await Promise.all([...new Set(ids)].map(async (id) => [id, await at(id)] as const));
  return new Map(found.flatMap(([id, value]) => (value === null ? [] : [[id, value] as const])));
}
