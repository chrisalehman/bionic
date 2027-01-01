// The reading of the protected store, for an operation that gathers what its rules rest on. What could not be read whole is told of in
// words, and whoever asked says whether anything is given then.
import { type IdsOf, type NotRead, type OneUseFormat, pathOf, read, type RecordFormat } from "../formats/format.ts";
import type { NotOwned } from "../system/owned.ts";
import type { Unread } from "../system/paths.ts";
import { readKept, type Store } from "../system/store.ts";

/** Told of each thing that could not be read whole. Where it throws, nothing is given; where it does not, the rest is read on. */
export type OnUnread = (what: string) => void;
export const why = (fault: NotRead | NotOwned | Unread): string => ("why" in fault ? fault.why : fault.code);

/** The entries of a record. What could not be read of it is told of; what is sound of it is given. */
export async function recordAt<T, Kind extends string>(format: RecordFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, what: string, store: Store, unread: OnUnread): Promise<readonly T[]> {
  const record = read(format, await readKept(pathOf(store.protected, format.place, ids)));
  if (!record.ok) {
    unread(`${what} was not read: ${why(record.error)}`);
    return [];
  }
  const [damaged] = record.value.damaged;
  if (damaged !== undefined) unread(`${what} is damaged at line ${damaged.line}`);
  return record.value.entries;
}

/** What a one-use file holds, and null where there is none. */
export async function valueAt<T, Kind extends string>(format: OneUseFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, what: string, store: Store, unread: OnUnread): Promise<T | null> {
  const file = read(format, await readKept(pathOf(store.protected, format.place, ids)));
  if (file.ok) return file.value.found ? file.value.value : null;
  unread(`${what} was not read: ${why(file.error)}`);
  return null;
}

/** What was found under each id, without those under which nothing was. */
export async function valuesOf<Key, T>(ids: readonly Key[], at: (id: Key) => Promise<T | null>): Promise<ReadonlyMap<Key, T>> {
  const found = await Promise.all([...new Set(ids)].map(async (id) => [id, await at(id)] as const));
  return new Map(found.flatMap(([id, value]) => (value === null ? [] : [[id, value] as const])));
}
